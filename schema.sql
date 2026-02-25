-- =========================================================
--  ENROLLMENT SYSTEM — NORMALIZED DATABASE SCHEMA
--  Normal Form: Third Normal Form (3NF)
--  Database: SQLite  (used by server.js via enrollment.db)
--
--  NOTE ON AUTO-INCREMENT:
--    SQLite: "INTEGER PRIMARY KEY" is already auto-increment.
--    The AUTOINCREMENT keyword is NOT needed and has been
--    intentionally removed to avoid syntax errors.
--
--  TABLE RELATIONSHIPS:
--
--    grade_levels ──┐
--    statuses ──────┼──→ enrollments ←── students
--    parents ───────┘    (application links all entities)
--    relations ──→ parents
--    admin (standalone)
-- =========================================================


-- ---------------------------------------------------------
-- LOOKUP TABLE 1: grade_levels
--   Stores the available grade levels.
--   Separated so you can easily add/remove grades without
--   changing any other table.
--
--   WHY SEPARATE? → "grade_level" used to be a plain text
--   column in students. Normalizing it removes data
--   repetition and allows easy updates (1NF → 2NF).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS grade_levels (
    id         INTEGER PRIMARY KEY,   -- auto-increments in SQLite
    name       TEXT    NOT NULL UNIQUE,  -- e.g. 'Kinder', 'Grade 1'
    sort_order INTEGER NOT NULL          -- controls display order
);

-- Seed the grade levels (INSERT OR IGNORE = skip if already exists)
INSERT OR IGNORE INTO grade_levels (name, sort_order) VALUES
    ('Kinder',  1),
    ('Grade 1', 2),
    ('Grade 2', 3),
    ('Grade 3', 4),
    ('Grade 4', 5),
    ('Grade 5', 6),
    ('Grade 6', 7);


-- ---------------------------------------------------------
-- LOOKUP TABLE 2: enrollment_statuses
--   Stores the valid enrollment status values.
--   Prevents typos and makes status changes easy.
--
--   WHY SEPARATE? → Before normalization, status was free
--   text stored directly in the student row, which caused
--   inconsistent values. Separating it enforces integrity (2NF).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS enrollment_statuses (
    id   INTEGER PRIMARY KEY,         -- auto-increments in SQLite
    name TEXT    NOT NULL UNIQUE      -- 'Pending', 'Approved', 'Rejected'
);

-- id=1 → Pending, id=2 → Approved, id=3 → Rejected
INSERT OR IGNORE INTO enrollment_statuses (id, name) VALUES
    (1, 'Pending'),
    (2, 'Approved'),
    (3, 'Rejected');


-- ---------------------------------------------------------
-- LOOKUP TABLE 3: relations
--   Stores valid parent/guardian relationship types.
--
--   WHY SEPARATE? → parent_relation was free text before,
--   leading to inconsistent values like "mom", "Mother",
--   "MOTHER". A lookup table enforces data integrity (3NF).
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS relations (
    id   INTEGER PRIMARY KEY,         -- auto-increments in SQLite
    name TEXT    NOT NULL UNIQUE      -- 'Mother', 'Father', etc.
);

INSERT OR IGNORE INTO relations (name) VALUES
    ('Mother'),
    ('Father'),
    ('Guardian'),
    ('Grandparent'),
    ('Other');


-- ---------------------------------------------------------
-- TABLE: students
--   Stores ONLY the child's personal information.
--   Parent info and enrollment info live in their own tables.
--
--   WHY SEPARATE? → Mixing child and parent data in one table
--   creates a transitive dependency (parent info depends on
--   parent_id, not student_id). Separating them achieves 3NF.
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS students (
    id         INTEGER PRIMARY KEY,   -- auto-increments in SQLite
    student_no TEXT    NOT NULL UNIQUE,  -- e.g. '2024-00001'
    first_name TEXT    NOT NULL,
    last_name  TEXT    NOT NULL,
    birth_date TEXT    NOT NULL,         -- stored as YYYY-MM-DD
    gender     TEXT    NOT NULL CHECK (gender IN ('Male', 'Female')),
    address    TEXT    NOT NULL
);


-- ---------------------------------------------------------
-- TABLE: parents
--   Stores parent/guardian information AND their login
--   account credentials (email + password).
--
--   WHY SEPARATE FROM STUDENTS? → A parent is a different
--   entity from a child. Their info should not be stored
--   in the students table (violates 3NF if it were).
--
--   relation_id is a FOREIGN KEY → relations(id)
--   so the relationship type comes from the lookup table.
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS parents (
    id          INTEGER PRIMARY KEY,  -- auto-increments in SQLite
    full_name   TEXT    NOT NULL,
    relation_id INTEGER NOT NULL REFERENCES relations(id),
    contact_no  TEXT    NOT NULL,
    email       TEXT    NOT NULL UNIQUE,  -- used as login username
    password    TEXT    NOT NULL
);


-- ---------------------------------------------------------
-- TABLE: enrollments
--   The CENTRAL table. One row = one enrollment application.
--   Links a student to a parent, grade level, and status.
--
--   All fields are FOREIGN KEYS — no data is duplicated here,
--   only references. This is the principal feature of 3NF.
--
--   Foreign Keys:
--     student_id      → students(id)
--     parent_id       → parents(id)
--     grade_level_id  → grade_levels(id)
--     status_id       → enrollment_statuses(id)
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS enrollments (
    id             INTEGER PRIMARY KEY,  -- auto-increments in SQLite
    student_id     INTEGER NOT NULL REFERENCES students(id),
    parent_id      INTEGER NOT NULL REFERENCES parents(id),
    grade_level_id INTEGER NOT NULL REFERENCES grade_levels(id),
    status_id      INTEGER NOT NULL DEFAULT 1
                           REFERENCES enrollment_statuses(id),  -- 1 = Pending
    applied_at     TEXT    NOT NULL DEFAULT (datetime('now'))
);


-- ---------------------------------------------------------
-- TABLE: admin
--   School staff login credentials.
--   Completely separate from student/parent data.
-- ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS admin (
    id       INTEGER PRIMARY KEY,  -- auto-increments in SQLite
    username TEXT    NOT NULL UNIQUE,
    password TEXT    NOT NULL
);

-- Default admin account  →  username: admin   password: admin123
INSERT OR IGNORE INTO admin (username, password)
VALUES ('admin', 'admin123');
