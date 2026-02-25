// =========================================================
//  ENROLLMENT SYSTEM — BACKEND SERVER
//  Stack: Node.js + Express + SQLite (Normalized DB)
//  Run with: node server.js
//  Opens at: http://localhost:3000
// =========================================================

const express = require('express');
const sqlite3 = require('sqlite3').verbose();
const { open } = require('sqlite');
const path = require('path');
const fs = require('fs');

const app = express();
const PORT = 3000;

// ---------------------------------------------------------
// MIDDLEWARE
// ---------------------------------------------------------
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// ---------------------------------------------------------
// DATABASE SETUP
// ---------------------------------------------------------
let db;

async function initDatabase() {
    const dbPath = path.join(__dirname, 'enrollment.db');

    // Delete old DB so the normalized schema is always applied fresh
    if (fs.existsSync(dbPath)) fs.unlinkSync(dbPath);

    db = await open({ filename: dbPath, driver: sqlite3.Database });

    // Enable foreign key enforcement (SQLite has this off by default)
    await db.run('PRAGMA foreign_keys = ON');

    // Read and execute schema.sql (creates all tables + seeds lookup data)
    const schema = fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8');
    await db.exec(schema);

    console.log('✅ Database ready (normalized schema loaded)');
}

// ---------------------------------------------------------
// HELPER: Generate Student Number  e.g. "2024-00001"
// ---------------------------------------------------------
async function generateStudentNo() {
    const year = new Date().getFullYear();
    const row = await db.get('SELECT COUNT(*) as total FROM students');
    const count = row.total + 1;
    return `${year}-${String(count).padStart(5, '0')}`;
}

// =========================================================
//  ROUTES — LOOKUP DATA (for dropdown menus in the form)
// =========================================================

// GET /api/grade-levels  →  returns all grade levels
app.get('/api/grade-levels', async (req, res) => {
    try {
        const rows = await db.all(
            'SELECT id, name FROM grade_levels ORDER BY sort_order'
        );
        res.json(rows);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/relations  →  returns all parent relation types
app.get('/api/relations', async (req, res) => {
    try {
        const rows = await db.all(
            'SELECT id, name FROM relations ORDER BY id'
        );
        res.json(rows);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// =========================================================
//  ROUTES — STUDENT REGISTRATION
// =========================================================

// POST /api/register
//   Steps:
//   1. Insert parent/account into parents table
//   2. Insert child info into students table
//   3. Insert enrollment record that links them both
app.post('/api/register', async (req, res) => {
    try {
        const {
            first_name, last_name, birth_date, gender, address,
            grade_level_id, relation_id,
            parent_name, parent_contact,
            email, password
        } = req.body;

        // Validate — all fields are required
        if (!first_name || !last_name || !birth_date || !gender || !address ||
            !grade_level_id || !relation_id || !parent_name || !parent_contact ||
            !email || !password) {
            return res.status(400).json({ error: 'All fields are required.' });
        }

        // Check if email is already registered
        const existing = await db.get(
            'SELECT id FROM parents WHERE email = ?', [email]
        );
        if (existing) {
            return res.status(400).json({ error: 'Email is already registered.' });
        }

        // STEP 1: Insert parent record
        const parentResult = await db.run(
            `INSERT INTO parents (full_name, relation_id, contact_no, email, password)
             VALUES (?, ?, ?, ?, ?)`,
            [parent_name, relation_id, parent_contact, email, password]
        );
        const parentId = parentResult.lastID;

        // STEP 2: Insert child (student) record
        const studentNo = await generateStudentNo();
        const studentResult = await db.run(
            `INSERT INTO students
                (student_no, first_name, last_name, birth_date, gender, address)
             VALUES (?, ?, ?, ?, ?, ?)`,
            [studentNo, first_name, last_name, birth_date, gender, address]
        );
        const studentId = studentResult.lastID;

        // STEP 3: Insert enrollment record
        // Links student + parent + grade_level  (status defaults to 1 = Pending)
        await db.run(
            `INSERT INTO enrollments (student_id, parent_id, grade_level_id, status_id)
             VALUES (?, ?, ?, 1)`,
            [studentId, parentId, grade_level_id]
        );

        res.json({
            message: 'Registration successful!',
            student_no: studentNo,
            name: `${first_name} ${last_name}`
        });

    } catch (err) {
        // Always return JSON so the frontend can display the error
        console.error('Register error:', err.message);
        res.status(500).json({ error: err.message });
    }
});

// =========================================================
//  ROUTES — ADMIN
// =========================================================

// POST /api/admin/login
app.post('/api/admin/login', async (req, res) => {
    try {
        const { username, password } = req.body;
        const admin = await db.get(
            'SELECT * FROM admin WHERE username = ? AND password = ?',
            [username, password]
        );
        if (!admin) {
            return res.status(401).json({ error: 'Invalid admin credentials.' });
        }
        res.json({ message: 'Login successful', username: admin.username });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/admin/students
//   Returns all enrollments using JOINs across all related tables
app.get('/api/admin/students', async (req, res) => {
    try {
        const rows = await db.all(`
            SELECT
                e.id              AS enrollment_id,
                e.applied_at,
                s.student_no,
                s.first_name,
                s.last_name,
                s.birth_date,
                s.gender,
                s.address,
                gl.name           AS grade_level,
                p.full_name       AS parent_name,
                p.contact_no      AS parent_contact,
                p.email,
                r.name            AS parent_relation,
                es.id             AS status_id,
                es.name           AS status
            FROM       enrollments          e
            JOIN       students             s   ON e.student_id     = s.id
            JOIN       parents              p   ON e.parent_id      = p.id
            JOIN       grade_levels         gl  ON e.grade_level_id = gl.id
            JOIN       enrollment_statuses  es  ON e.status_id      = es.id
            JOIN       relations            r   ON p.relation_id    = r.id
            ORDER BY e.applied_at DESC
        `);
        res.json(rows);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// GET /api/admin/students/:id  →  full details of one enrollment record
app.get('/api/admin/students/:id', async (req, res) => {
    try {
        const row = await db.get(`
            SELECT
                e.id AS enrollment_id, e.applied_at,
                s.student_no, s.first_name, s.last_name,
                s.birth_date, s.gender, s.address,
                gl.name   AS grade_level,
                p.full_name AS parent_name,
                p.contact_no AS parent_contact,
                p.email,
                r.name    AS parent_relation,
                es.name   AS status
            FROM enrollments          e
            JOIN students             s   ON e.student_id     = s.id
            JOIN parents              p   ON e.parent_id      = p.id
            JOIN grade_levels         gl  ON e.grade_level_id = gl.id
            JOIN enrollment_statuses  es  ON e.status_id      = es.id
            JOIN relations            r   ON p.relation_id    = r.id
            WHERE e.id = ?
        `, [req.params.id]);

        if (!row) return res.status(404).json({ error: 'Enrollment not found.' });
        res.json(row);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// POST /api/admin/validate/:id
//   Admin approves or rejects an enrollment.
//   Looks up the status_id from the enrollment_statuses table.
app.post('/api/admin/validate/:id', async (req, res) => {
    try {
        const { action } = req.body;

        const statusRow = await db.get(
            'SELECT id FROM enrollment_statuses WHERE name = ?', [action]
        );
        if (!statusRow) {
            return res.status(400).json({
                error: 'Invalid action. Use "Approved" or "Rejected".'
            });
        }

        await db.run(
            'UPDATE enrollments SET status_id = ? WHERE id = ?',
            [statusRow.id, req.params.id]
        );
        res.json({ message: `Student has been ${action}.` });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// =========================================================
//  ROUTES — STUDENT PROGRESS CHECK
// =========================================================

// POST /api/progress
//   Parent enters email + password to check enrollment status
app.post('/api/progress', async (req, res) => {
    try {
        const { email, password } = req.body;

        const row = await db.get(`
            SELECT
                s.student_no,
                s.first_name,
                s.last_name,
                gl.name   AS grade_level,
                p.full_name AS parent_name,
                es.name   AS status,
                e.applied_at
            FROM parents              p
            JOIN enrollments          e   ON e.parent_id      = p.id
            JOIN students             s   ON e.student_id     = s.id
            JOIN grade_levels         gl  ON e.grade_level_id = gl.id
            JOIN enrollment_statuses  es  ON e.status_id      = es.id
            WHERE p.email = ? AND p.password = ?
        `, [email, password]);

        if (!row) {
            return res.status(404).json({
                error: 'No account found. Please check your email and password.'
            });
        }
        res.json(row);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// =========================================================
//  GLOBAL ERROR HANDLER
//   Catches any unhandled errors from routes and returns
//   JSON instead of the default HTML error page.
// =========================================================
app.use((err, req, res, next) => {
    console.error('Unhandled error:', err.message);
    res.status(500).json({ error: err.message });
});

// =========================================================
//  START SERVER
// =========================================================
initDatabase().then(() => {
    app.listen(PORT, () => {
        console.log(`🚀 Enrollment System running at http://localhost:${PORT}`);
    });
}).catch(err => {
    console.error('❌ Failed to start server:', err.message);
    process.exit(1);
});
