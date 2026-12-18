# Tom Ford Collection SQL

A self-contained SQLite project for exploring Tom Ford's fragrance lines and a small menswear / eyewear wardrobe. The catalog covers Private Blend and Signature scents, published-style note pyramids, bottle sizes, named tailoring, and curated outfit pairings.

**Sample-data notice:** fragrance names, launch years, concentrations, and note pyramids follow widely cited house and Fragrantica listings. Bottle prices, sample ratings, wardrobe prices, and look pairings are curated sample data for SQL analytics. They are not official retail prices or consumer scores.

## What is in this folder

| File | Role |
| --- | --- |
| `schema.sql` | Normalized tables, foreign keys, checks, and indexes |
| `seed.sql` | 18 fragrances, 116 notes, 74 bottles, 12 wardrobe pieces, 10 looks |
| `queries.sql` | Ten commented analytical queries |
| `.gitignore` | Keeps generated `*.db` files out of git |

## Run everything locally

From the repository root, with `sqlite3` installed:

```bash
cd tom-ford-collection-sql && sqlite3 tomford.db < schema.sql && sqlite3 tomford.db < seed.sql && sqlite3 tomford.db < queries.sql
```

That rebuilds `tomford.db` and prints every query. The database file is gitignored.

To open the catalog interactively afterwards:

```bash
sqlite3 tomford.db
```

## Schema

Four collections sit at the top: Private Blend, Signature, Menswear, and Eyewear. Fragrances belong to a scent family and a fragrance collection. Notes are stored once and attached to a pyramid layer. Bottle sizes hang off each fragrance. Looks join wardrobe pieces to one or more fragrances.

```mermaid
erDiagram
    collections ||--o{ fragrances : houses
    collections ||--o{ wardrobe_pieces : houses
    scent_families ||--o{ fragrances : classifies
    fragrances ||--o{ fragrance_notes : pyramid
    scent_notes ||--o{ fragrance_notes : appears_in
    fragrances ||--o{ bottle_sizes : sold_as
    wardrobe_categories ||--o{ wardrobe_pieces : groups
    looks ||--o{ look_pieces : includes
    wardrobe_pieces ||--o{ look_pieces : used_in
    looks ||--o{ look_fragrances : paired_with
    fragrances ||--o{ look_fragrances : worn_with

    collections {
        int collection_id PK
        text name
        text category
    }
    fragrances {
        int fragrance_id PK
        int collection_id FK
        int family_id FK
        text name
        int launch_year
        text concentration
        text gender_positioning
        text primary_season
        text occasion
        real sample_rating
    }
    scent_notes {
        int note_id PK
        text name
        text note_family
    }
    fragrance_notes {
        int fragrance_id FK
        int note_id FK
        text pyramid_layer
    }
    bottle_sizes {
        int bottle_id PK
        int fragrance_id FK
        int volume_ml
        real sample_price_usd
    }
    wardrobe_pieces {
        int piece_id PK
        int collection_id FK
        int category_id FK
        text name
        real sample_price_usd
    }
    looks {
        int look_id PK
        text name
        text season
        text occasion
    }
```

## Catalog snapshot

- **Private Blend (13):** Oud Wood, Tobacco Vanille, Tuscan Leather, Neroli Portofino, Noir de Noir, White Suede, Café Rose, Costa Azzurra, Soleil Blanc, Lost Cherry, Beau de Jour, Bitter Peach, Ébène Fumé
- **Signature (5):** Black Orchid, Grey Vetiver, Noir, Noir Extreme, Ombré Leather
- **Menswear:** O'Connor suit, Shelton tuxedo, Windsor flannel suit, cashmere turtleneck, leather Chelsea boots, cashmere overcoat, evening shirt, silk-cotton polo, suede loafers
- **Eyewear:** Snowdon FT0237, Marko aviators, soft-square optical frames

Neroli Portofino is dated 2007, matching the original Private Blend launch. Costa Azzurra uses the 2014 Private Blend pyramid.

## Query highlights

Verified locally with SQLite 3.45. Every query in `queries.sql` returned rows.

**Best value by price-per-mL.** Private Blend's best sample unit price is Neroli Portofino 250 ml at **$3.16/ml**. Signature's best is Grey Vetiver 150 ml at **$1.70/ml**. `RANK()` keeps the four classic 250 ml Private Blend bottles tied at rank 2.

**Private Blend vs Signature notes.** Amber is the most common note on both lines (7 Private Blend scents, 5 Signature scents). Private Blend then leans vanilla, patchouli, sandalwood, and tonka. Signature's next notes are nutmeg, patchouli, vanilla, and vetiver.

**If you like Oud Wood.** The closest sample neighbours by shared notes are Bitter Peach (5 shared notes, 23.8% overlap), Noir Extreme, Lost Cherry, Costa Azzurra, and Black Orchid.

**Seasonal capsules.** Winter black-tie pairs the Shelton tuxedo with Tobacco Vanille or Noir Extreme. Autumn leather weekend pairs cashmere, Chelsea boots, and Snowdon sunglasses with Ombré Leather or Tuscan Leather. Summer terrace pairs Soleil Blanc with a silk-cotton polo and Marko aviators.

**Launch eras.** The founding window (2006–2009) accounts for 8 of 18 catalog scents. A running total climbs from Black Orchid in 2006 to Ébène Fumé in 2021.

**Luxury tiers.** Sample 50 ml prices fall into three bands: Signature core (~$162 average), Private Blend classic (~$385), and Private Blend prestige (~$414).

**Full-look spend.** The overcoat night walk is the most expensive sample capsule at **$9,565** including a 50 ml bottle. The summer terrace is the lightest at **$1,625**.

## Query techniques used

- CTEs for priced bottles, note overlap, wardrobe spend, and daypart shares
- Window functions: `RANK()`, `DENSE_RANK()`, running `SUM()`, and partitioned `AVG()`
- Multi-table joins across collections, pyramids, bottles, looks, and wardrobe
- Aggregations with `GROUP_CONCAT`, `COUNT`, and `CASE` for eras, luxury tiers, and pyramid shape
