-- Tom Ford Collection SQL
-- Normalized SQLite schema for Private Blend, Signature, menswear, and eyewear.
-- Prices and ratings stored later in seed.sql are curated sample data for analytics.

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS look_fragrances;
DROP TABLE IF EXISTS look_pieces;
DROP TABLE IF EXISTS looks;
DROP TABLE IF EXISTS wardrobe_pieces;
DROP TABLE IF EXISTS wardrobe_categories;
DROP TABLE IF EXISTS bottle_sizes;
DROP TABLE IF EXISTS fragrance_notes;
DROP TABLE IF EXISTS scent_notes;
DROP TABLE IF EXISTS fragrances;
DROP TABLE IF EXISTS scent_families;
DROP TABLE IF EXISTS collections;

CREATE TABLE collections (
    collection_id   INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL UNIQUE,
    category        TEXT    NOT NULL CHECK (category IN ('fragrance', 'fashion', 'eyewear')),
    launched_year   INTEGER CHECK (launched_year IS NULL OR launched_year BETWEEN 2005 AND 2030),
    description     TEXT    NOT NULL
);

CREATE TABLE scent_families (
    family_id       INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL UNIQUE,
    description     TEXT    NOT NULL
);

CREATE TABLE fragrances (
    fragrance_id        INTEGER PRIMARY KEY,
    collection_id       INTEGER NOT NULL REFERENCES collections (collection_id),
    family_id           INTEGER NOT NULL REFERENCES scent_families (family_id),
    name                TEXT    NOT NULL UNIQUE,
    launch_year         INTEGER NOT NULL CHECK (launch_year BETWEEN 2005 AND 2030),
    concentration       TEXT    NOT NULL CHECK (concentration IN ('Eau de Toilette', 'Eau de Parfum', 'Parfum')),
    gender_positioning  TEXT    NOT NULL CHECK (gender_positioning IN ('unisex', 'masculine', 'feminine', 'masculine-leaning', 'feminine-leaning')),
    primary_season      TEXT    NOT NULL CHECK (primary_season IN ('spring', 'summer', 'fall', 'winter', 'all-season')),
    occasion            TEXT    NOT NULL CHECK (occasion IN ('daytime', 'office', 'evening', 'black-tie', 'weekend')),
    sample_rating       REAL    NOT NULL CHECK (sample_rating BETWEEN 1.0 AND 5.0),
    tagline             TEXT    NOT NULL
);

CREATE TABLE scent_notes (
    note_id         INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL UNIQUE,
    note_family     TEXT    NOT NULL CHECK (note_family IN (
                        'citrus', 'spice', 'floral', 'wood', 'resin',
                        'leather', 'gourmand', 'musk', 'aromatic',
                        'fruit', 'amber', 'aquatic', 'smoke', 'green'
                    ))
);

CREATE TABLE fragrance_notes (
    fragrance_id    INTEGER NOT NULL REFERENCES fragrances (fragrance_id),
    note_id         INTEGER NOT NULL REFERENCES scent_notes (note_id),
    pyramid_layer   TEXT    NOT NULL CHECK (pyramid_layer IN ('top', 'heart', 'base')),
    PRIMARY KEY (fragrance_id, note_id, pyramid_layer)
);

CREATE TABLE bottle_sizes (
    bottle_id           INTEGER PRIMARY KEY,
    fragrance_id        INTEGER NOT NULL REFERENCES fragrances (fragrance_id),
    volume_ml           INTEGER NOT NULL CHECK (volume_ml > 0),
    sample_price_usd    REAL    NOT NULL CHECK (sample_price_usd > 0),
    UNIQUE (fragrance_id, volume_ml)
);

CREATE TABLE wardrobe_categories (
    category_id     INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL UNIQUE
);

CREATE TABLE wardrobe_pieces (
    piece_id            INTEGER PRIMARY KEY,
    collection_id       INTEGER NOT NULL REFERENCES collections (collection_id),
    category_id         INTEGER NOT NULL REFERENCES wardrobe_categories (category_id),
    name                TEXT    NOT NULL UNIQUE,
    material            TEXT    NOT NULL,
    colorway            TEXT    NOT NULL,
    primary_season      TEXT    NOT NULL CHECK (primary_season IN ('spring', 'summer', 'fall', 'winter', 'all-season')),
    occasion            TEXT    NOT NULL CHECK (occasion IN ('daytime', 'office', 'evening', 'black-tie', 'weekend')),
    sample_price_usd    REAL    NOT NULL CHECK (sample_price_usd > 0)
);

CREATE TABLE looks (
    look_id         INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL UNIQUE,
    season          TEXT    NOT NULL CHECK (season IN ('spring', 'summer', 'fall', 'winter', 'all-season')),
    occasion        TEXT    NOT NULL CHECK (occasion IN ('daytime', 'office', 'evening', 'black-tie', 'weekend')),
    description     TEXT    NOT NULL
);

CREATE TABLE look_pieces (
    look_id         INTEGER NOT NULL REFERENCES looks (look_id),
    piece_id        INTEGER NOT NULL REFERENCES wardrobe_pieces (piece_id),
    PRIMARY KEY (look_id, piece_id)
);

CREATE TABLE look_fragrances (
    look_id         INTEGER NOT NULL REFERENCES looks (look_id),
    fragrance_id    INTEGER NOT NULL REFERENCES fragrances (fragrance_id),
    pairing_note    TEXT    NOT NULL,
    PRIMARY KEY (look_id, fragrance_id)
);

CREATE INDEX idx_fragrances_collection ON fragrances (collection_id);
CREATE INDEX idx_fragrances_family ON fragrances (family_id);
CREATE INDEX idx_fragrances_year ON fragrances (launch_year);
CREATE INDEX idx_fragrance_notes_note ON fragrance_notes (note_id);
CREATE INDEX idx_bottle_sizes_fragrance ON bottle_sizes (fragrance_id);
CREATE INDEX idx_wardrobe_collection ON wardrobe_pieces (collection_id);
CREATE INDEX idx_look_pieces_piece ON look_pieces (piece_id);
CREATE INDEX idx_look_fragrances_fragrance ON look_fragrances (fragrance_id);
