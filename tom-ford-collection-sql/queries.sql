-- Tom Ford Collection SQL — analytical queries
-- Run after schema.sql and seed.sql.
-- All prices and ratings below come from curated sample data.

.headers on
.mode column

.print
.print ============================================================
.print 1. Best value by price-per-mL (RANK within each collection)
.print ============================================================
-- Larger Private Blend bottles usually win on unit price. RANK() shows
-- ties when two SKUs share the same dollars-per-millilitre.

WITH priced AS (
    SELECT
        c.name AS collection,
        f.name AS fragrance,
        b.volume_ml,
        b.sample_price_usd,
        ROUND(b.sample_price_usd / b.volume_ml, 2) AS usd_per_ml
    FROM bottle_sizes b
    JOIN fragrances f ON f.fragrance_id = b.fragrance_id
    JOIN collections c ON c.collection_id = f.collection_id
),
ranked AS (
    SELECT
        collection,
        fragrance,
        volume_ml,
        sample_price_usd,
        usd_per_ml,
        RANK() OVER (
            PARTITION BY collection
            ORDER BY usd_per_ml ASC, volume_ml DESC
        ) AS value_rank
    FROM priced
)
SELECT collection, fragrance, volume_ml, sample_price_usd, usd_per_ml, value_rank
FROM ranked
WHERE value_rank <= 5
ORDER BY collection, value_rank, fragrance, volume_ml;

.print
.print ============================================================
.print 2. Signature scent notes: Private Blend vs Signature
.print ============================================================
-- Count how many fragrances in each line carry a note, then keep the
-- notes that actually distinguish the two catalogs.

WITH note_usage AS (
    SELECT
        c.name AS collection,
        n.name AS note,
        n.note_family,
        COUNT(DISTINCT fn.fragrance_id) AS fragrance_count
    FROM fragrance_notes fn
    JOIN scent_notes n ON n.note_id = fn.note_id
    JOIN fragrances f ON f.fragrance_id = fn.fragrance_id
    JOIN collections c ON c.collection_id = f.collection_id
    WHERE c.name IN ('Private Blend', 'Signature')
    GROUP BY c.name, n.name, n.note_family
),
ranked AS (
    SELECT
        collection,
        note,
        note_family,
        fragrance_count,
        DENSE_RANK() OVER (
            PARTITION BY collection
            ORDER BY fragrance_count DESC, note
        ) AS note_rank
    FROM note_usage
)
SELECT collection, note_rank, note, note_family, fragrance_count
FROM ranked
WHERE note_rank <= 8
ORDER BY collection, note_rank, note;

.print
.print ============================================================
.print 3. If you like Oud Wood, try these (scent-note overlap)
.print ============================================================
-- Jaccard-style overlap: shared notes divided by the union of both
-- pyramids. Higher overlap means a closer neighbour, not a clone.

WITH oud AS (
    SELECT DISTINCT fn.note_id
    FROM fragrance_notes fn
    JOIN fragrances f ON f.fragrance_id = fn.fragrance_id
    WHERE f.name = 'Oud Wood'
),
candidate_notes AS (
    SELECT DISTINCT f.fragrance_id, f.name, fn.note_id
    FROM fragrances f
    JOIN fragrance_notes fn ON fn.fragrance_id = f.fragrance_id
    WHERE f.name <> 'Oud Wood'
),
scored AS (
    SELECT
        c.name AS fragrance,
        COUNT(DISTINCT CASE WHEN o.note_id IS NOT NULL THEN c.note_id END) AS shared_notes,
        COUNT(DISTINCT c.note_id) AS candidate_notes,
        (SELECT COUNT(*) FROM oud) AS oud_notes
    FROM candidate_notes c
    LEFT JOIN oud o ON o.note_id = c.note_id
    GROUP BY c.fragrance_id, c.name
)
SELECT
    fragrance,
    shared_notes,
    candidate_notes,
    ROUND(
        100.0 * shared_notes / (oud_notes + candidate_notes - shared_notes),
        1
    ) AS overlap_pct,
    RANK() OVER (
        ORDER BY shared_notes DESC,
                 1.0 * shared_notes / (oud_notes + candidate_notes - shared_notes) DESC
    ) AS neighbour_rank
FROM scored
WHERE shared_notes > 0
ORDER BY neighbour_rank, fragrance
LIMIT 10;

.print
.print ============================================================
.print 4. Seasonal capsule: wardrobe + fragrance pairings
.print ============================================================
-- One row per look, with the pieces that make the capsule and the
-- fragrance chosen for that season and occasion.

WITH wardrobe AS (
    SELECT
        lp.look_id,
        GROUP_CONCAT(p.name, ', ') AS pieces,
        SUM(p.sample_price_usd) AS wardrobe_sample_usd
    FROM look_pieces lp
    JOIN wardrobe_pieces p ON p.piece_id = lp.piece_id
    GROUP BY lp.look_id
),
paired AS (
    SELECT
        lf.look_id,
        GROUP_CONCAT(f.name, ', ') AS fragrances
    FROM look_fragrances lf
    JOIN fragrances f ON f.fragrance_id = lf.fragrance_id
    GROUP BY lf.look_id
)
SELECT
    l.season,
    l.occasion,
    l.name AS look,
    w.pieces AS wardrobe,
    pr.fragrances,
    ROUND(w.wardrobe_sample_usd, 0) AS wardrobe_sample_usd
FROM looks l
JOIN wardrobe w ON w.look_id = l.look_id
JOIN paired pr ON pr.look_id = l.look_id
ORDER BY
    CASE l.season
        WHEN 'spring' THEN 1
        WHEN 'summer' THEN 2
        WHEN 'fall' THEN 3
        WHEN 'winter' THEN 4
        ELSE 5
    END,
    l.name;

.print
.print ============================================================
.print 5. Decade / era launch trends with a running catalog total
.print ============================================================
-- Bucket launches into house eras, then keep a running count so the
-- catalog growth is visible year by year.

WITH yearly AS (
    SELECT
        f.launch_year,
        CASE
            WHEN f.launch_year BETWEEN 2006 AND 2009 THEN 'Founding era (2006-2009)'
            WHEN f.launch_year BETWEEN 2010 AND 2015 THEN 'Expansion era (2010-2015)'
            ELSE 'Modern era (2016-2021)'
        END AS era,
        COUNT(*) AS launches,
        ROUND(AVG(f.sample_rating), 2) AS avg_sample_rating
    FROM fragrances f
    GROUP BY f.launch_year
)
SELECT
    era,
    launch_year,
    launches,
    avg_sample_rating,
    SUM(launches) OVER (
        ORDER BY launch_year
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_catalog_size
FROM yearly
ORDER BY launch_year;

.print
.print ============================================================
.print 6. Luxury-tier pricing breakdown (CASE on 50 ml sample price)
.print ============================================================
-- Signature 50 ml bottles sit in a lower sample tier than Private Blend.
-- CASE turns the continuous price into a readable luxury band.

WITH flagship AS (
    SELECT
        c.name AS collection,
        f.name AS fragrance,
        b.sample_price_usd AS sample_50ml_usd,
        CASE
            WHEN b.sample_price_usd < 180 THEN 'Signature core'
            WHEN b.sample_price_usd < 400 THEN 'Private Blend classic'
            ELSE 'Private Blend prestige'
        END AS luxury_tier
    FROM bottle_sizes b
    JOIN fragrances f ON f.fragrance_id = b.fragrance_id
    JOIN collections c ON c.collection_id = f.collection_id
    WHERE b.volume_ml = 50
)
SELECT
    luxury_tier,
    collection,
    COUNT(*) AS fragrance_count,
    ROUND(MIN(sample_50ml_usd), 0) AS min_50ml,
    ROUND(AVG(sample_50ml_usd), 0) AS avg_50ml,
    ROUND(MAX(sample_50ml_usd), 0) AS max_50ml
FROM flagship
GROUP BY luxury_tier, collection
ORDER BY avg_50ml, luxury_tier;

.print
.print ============================================================
.print 7. Sample-rating leaderboard (DENSE_RANK inside each line)
.print ============================================================
-- DENSE_RANK keeps tied scores on the same step, which RANK() would skip.

SELECT
    c.name AS collection,
    f.name AS fragrance,
    f.launch_year,
    f.sample_rating,
    DENSE_RANK() OVER (
        PARTITION BY c.name
        ORDER BY f.sample_rating DESC
    ) AS rating_rank,
    ROUND(
        AVG(f.sample_rating) OVER (PARTITION BY c.name),
        2
    ) AS collection_avg_rating
FROM fragrances f
JOIN collections c ON c.collection_id = f.collection_id
ORDER BY c.name, rating_rank, f.name;

.print
.print ============================================================
.print 8. Pyramid complexity: note counts by layer and family
.print ============================================================
-- A denser pyramid is not automatically better, but it is a useful
-- way to compare a three-note leather with a citrus cologne.

SELECT
    f.name AS fragrance,
    sf.name AS family,
    SUM(CASE WHEN fn.pyramid_layer = 'top' THEN 1 ELSE 0 END) AS top_notes,
    SUM(CASE WHEN fn.pyramid_layer = 'heart' THEN 1 ELSE 0 END) AS heart_notes,
    SUM(CASE WHEN fn.pyramid_layer = 'base' THEN 1 ELSE 0 END) AS base_notes,
    COUNT(*) AS total_notes,
    CASE
        WHEN COUNT(*) >= 16 THEN 'dense'
        WHEN COUNT(*) >= 10 THEN 'layered'
        ELSE 'spare'
    END AS pyramid_shape
FROM fragrances f
JOIN scent_families sf ON sf.family_id = f.family_id
JOIN fragrance_notes fn ON fn.fragrance_id = f.fragrance_id
GROUP BY f.fragrance_id, f.name, sf.name
ORDER BY total_notes DESC, f.name;

.print
.print ============================================================
.print 9. Full-look sample spend: wardrobe plus a 50 ml bottle
.print ============================================================
-- Adds the cheapest paired 50 ml fragrance to each look so a capsule
-- can be compared as one evening, not as isolated SKUs.

WITH wardrobe_spend AS (
    SELECT
        l.look_id,
        l.name AS look,
        l.season,
        SUM(p.sample_price_usd) AS wardrobe_sample_usd
    FROM looks l
    JOIN look_pieces lp ON lp.look_id = l.look_id
    JOIN wardrobe_pieces p ON p.piece_id = lp.piece_id
    GROUP BY l.look_id, l.name, l.season
),
fragrance_spend AS (
    SELECT
        lf.look_id,
        MIN(b.sample_price_usd) AS fragrance_50ml_usd
    FROM look_fragrances lf
    JOIN bottle_sizes b
      ON b.fragrance_id = lf.fragrance_id
     AND b.volume_ml = 50
    GROUP BY lf.look_id
)
SELECT
    w.season,
    w.look,
    w.wardrobe_sample_usd,
    fs.fragrance_50ml_usd,
    w.wardrobe_sample_usd + fs.fragrance_50ml_usd AS full_look_sample_usd,
    RANK() OVER (
        ORDER BY w.wardrobe_sample_usd + fs.fragrance_50ml_usd DESC
    ) AS spend_rank
FROM wardrobe_spend w
JOIN fragrance_spend fs ON fs.look_id = w.look_id
ORDER BY spend_rank, w.look;

.print
.print ============================================================
.print 10. Occasion map: which families dominate day vs night
.print ============================================================
-- CASE labels each fragrance as day or night, then a window share
-- shows how much of that half of the catalog each family occupies.

WITH labeled AS (
    SELECT
        f.name AS fragrance,
        sf.name AS family,
        f.occasion,
        CASE
            WHEN f.occasion IN ('daytime', 'office', 'weekend') THEN 'day'
            ELSE 'night'
        END AS daypart
    FROM fragrances f
    JOIN scent_families sf ON sf.family_id = f.family_id
),
family_share AS (
    SELECT
        daypart,
        family,
        COUNT(*) AS fragrance_count,
        ROUND(
            100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY daypart),
            1
        ) AS pct_of_daypart
    FROM labeled
    GROUP BY daypart, family
)
SELECT
    daypart,
    family,
    fragrance_count,
    pct_of_daypart,
    RANK() OVER (
        PARTITION BY daypart
        ORDER BY fragrance_count DESC, family
    ) AS family_rank
FROM family_share
ORDER BY daypart, family_rank, family;
