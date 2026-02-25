-- =========================================================
--  ENROLLMENT SYSTEM — POSTGRESQL SCHEMA (for Supabase)
--  Normal Form: Third Normal Form (3NF)
--
--  ⚠  Run THIS file in the Supabase SQL Editor.
--     The local server (server.js) uses schema.sql (SQLite).
--
--  KEY DIFFERENCES vs SQLite schema.sql:
--    SQLite               → PostgreSQL
--    INTEGER PRIMARY KEY  → SERIAL PRIMARY KEY  (auto-increment)
--    INSERT OR IGNORE     → ON CONFLICT DO NOTHING
--    datetime('now')      → NOW()
--
--  TABLE RELATIONSHIPS:
--    grade_levels ──┐
--    statuses ──────┼──→ enrollments ←── students
--    parents ───────┘
--    relations ──→ parents
--    admin (standalone)
-- =========================================================


-- ---------------------------------------------------------
-- LOOKUP TABLE 1: grade_levels
--   Stores the available grade levels (Kinder – Grade 6).
--
--   WHY SEPARATE? → Avoids repeating the grade name as free
--   text in every student row. Other tables reference it
--   by ID only. This removes data redundancy (1NF → 2NF).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS grade_levels (
    id         SERIAL      PRIMARY KEY,
    name       TEXT        NOT NULL UNIQUE,  -- e.g. 'Kinder', 'Grade 1'
    sort_order INTEGER     NOT NULL          -- controls display order
);

-- Seed grade levels  (ON CONFLICT DO NOTHING = skip if exists)
INSERT INTO grade_levels (name, sort_order) VALUES
    ('Kinder',  1),
    ('Grade 1', 2),
    ('Grade 2', 3),
    ('Grade 3', 4),
    ('Grade 4', 5),
    ('Grade 5', 6),
    ('Grade 6', 7)
ON CONFLICT DO NOTHING;


-- ---------------------------------------------------------
-- LOOKUP TABLE 2: enrollment_statuses
--   Stores valid enrollment status values.
--
--   WHY SEPARATE? → Before normalization, status was a free-
--   text column with no constraint. Inconsistent values like
--   "pending" vs "Pending" were possible. A lookup table
--   enforces data integrity (2NF rule against redundancy).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS enrollment_statuses (
    id   SERIAL PRIMARY KEY,
    name TEXT   NOT NULL UNIQUE   -- 'Pending', 'Approved', 'Rejected'
);

-- Explicit IDs used: 1=Pending  2=Approved  3=Rejected
-- The enrollments table defaults to status_id = 1 (Pending)
INSERT INTO enrollment_statuses (id, name) VALUES
    (1, 'Pending'),
    (2, 'Approved'),
    (3, 'Rejected')
ON CONFLICT DO NOTHING;


-- ---------------------------------------------------------
-- LOOKUP TABLE 3: relations
--   Stores valid parent/guardian relationship types.
--
--   WHY SEPARATE? → Storing 'Mother'/'Father' as free text
--   in every parent row duplicates data and allows typos.
--   A lookup table with a FK reference eliminates both (3NF).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS relations (
    id   SERIAL PRIMARY KEY,
    name TEXT   NOT NULL UNIQUE   -- 'Mother', 'Father', etc.
);

INSERT INTO relations (name) VALUES
    ('Mother'),
    ('Father'),
    ('Guardian'),
    ('Grandparent'),
    ('Other')
ON CONFLICT DO NOTHING;


-- ---------------------------------------------------------
-- TABLE: students
--   Stores ONLY the child's personal information.
--   No parent data. No enrollment data.
--
--   WHY SEPARATE? → Mixing child + parent data in one row
--   creates a transitive dependency: parent info depends on
--   parent identity, not on the child (violates 3NF).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS students (
    id         SERIAL      PRIMARY KEY,
    student_no TEXT        NOT NULL UNIQUE,  -- e.g. '2024-00001'
    first_name TEXT        NOT NULL,
    last_name  TEXT        NOT NULL,
    birth_date DATE        NOT NULL,
    gender     TEXT        NOT NULL CHECK (gender IN ('Male', 'Female')),
    address    TEXT        NOT NULL
);


-- ---------------------------------------------------------
-- TABLE: parents
--   Stores parent/guardian info and their login credentials.
--
--   WHY SEPARATE FROM STUDENTS? → A parent is its own entity.
--   Storing parent data inside the students table would mean
--   repeating parent info for siblings (violates 2NF),
--   and parent login details have no dependency on child data.
--
--   relation_id  →  FOREIGN KEY  →  relations(id)
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS parents (
    id          SERIAL  PRIMARY KEY,
    full_name   TEXT    NOT NULL,
    relation_id INTEGER NOT NULL REFERENCES relations(id),
    contact_no  TEXT    NOT NULL,
    email       TEXT    NOT NULL UNIQUE,   -- used as login identifier
    password    TEXT    NOT NULL
);


-- ---------------------------------------------------------
-- TABLE: enrollments
--   The CENTRAL table. One row = one enrollment application.
--   Contains ONLY foreign keys — no duplicated data.
--
--   This design enforces 3NF:
--   Every non-key column (status_id, applied_at) depends
--   entirely on the primary key (id), not on any other
--   non-key column.
--
--   Foreign Keys:
--     student_id      → students(id)
--     parent_id       → parents(id)
--     grade_level_id  → grade_levels(id)
--     status_id       → enrollment_statuses(id)
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS enrollments (
    id             SERIAL      PRIMARY KEY,
    student_id     INTEGER     NOT NULL REFERENCES students(id),
    parent_id      INTEGER     NOT NULL REFERENCES parents(id),
    grade_level_id INTEGER     NOT NULL REFERENCES grade_levels(id),
    status_id      INTEGER     NOT NULL DEFAULT 1
                               REFERENCES enrollment_statuses(id),  -- 1 = Pending
    applied_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


-- ---------------------------------------------------------
-- TABLE: admin
--   School staff login credentials.
--   Completely separate from student/parent data.
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS admin (
    id       SERIAL PRIMARY KEY,
    username TEXT   NOT NULL UNIQUE,
    password TEXT   NOT NULL
);

-- Default admin account  →  username: admin   password: admin123
INSERT INTO admin (username, password)
VALUES ('admin', 'admin123')
ON CONFLICT DO NOTHING;
