-- =============================================================================
-- Fairyland operational queries (PostgreSQL)
-- =============================================================================
-- Connect to database fairylandb, then run any statement below.
-- These are read/check queries for login, OTP, courses, and payments.
-- They do not change schema. Safe to run in psql, pgAdmin, or DBeaver.
-- =============================================================================

-- 1. Database check
SELECT current_database() AS database, current_user AS db_user, now() AS checked_at;

-- 2. Table inventory
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- 3. Find a login account by email, phone, or username (public_id)
-- Replace the value in both places.
SELECT id, public_id, email, phone, full_name, role, student_type, active
FROM users
WHERE lower(email) = lower('coaching.student@fairyland.local')
   OR phone = '9000002201'
   OR regexp_replace(coalesce(phone, ''), '\D', '', 'g') = '9000002201'
   OR lower(public_id) = lower('USR-2026-0008');

-- 4. Active users by role
SELECT role, student_type, count(*) AS total
FROM users
WHERE active = true
GROUP BY role, student_type
ORDER BY role, student_type;

-- 5. Latest OTP rows (hashes only; plaintext OTP is never stored)
SELECT id, destination, channel, verified, expires_at, created_at, verified_at
FROM login_otps
ORDER BY created_at DESC
LIMIT 20;

-- 6. Unused OTPs that are still valid
SELECT destination, channel, expires_at, created_at
FROM login_otps
WHERE verified = false
  AND expires_at > now()
ORDER BY created_at DESC;

-- 7. Mark expired unused OTPs as used
UPDATE login_otps
SET verified = true,
    verified_at = now()
WHERE verified = false
  AND expires_at <= now();

-- 8. Published coaching courses
SELECT id, title, price_inr, published, start_at, end_at, approval_status
FROM courses
ORDER BY created_at DESC;

-- 9. Student enrollments with course title
SELECT e.id, u.email, u.phone, c.title, e.status, e.enrolled_at, e.expires_at
FROM enrollments e
JOIN users u ON u.id = e.student_id
JOIN courses c ON c.id = e.course_id
ORDER BY e.enrolled_at DESC;

-- 10. Payments waiting for verification
SELECT id, student_email, course_title, amount_inr, method, utr_number, status, created_at
FROM payments
ORDER BY created_at DESC
LIMIT 50;

-- 11. Payment verification rows
SELECT id, payment_id, utr_number, verification_status, verified_at, created_at
FROM payment_verifications
ORDER BY created_at DESC
LIMIT 50;

-- 12. Schema column catalog
SELECT table_name, column_name, data_type
FROM schema_columns
ORDER BY table_name, column_name;

-- 13. Insert admin, teacher, and coaching student accounts
-- Run infra/postgres/insert_admin_teacher_student.sql
--   Admin:   coaching.admin@fairyland.local     / Admin@12345
--   Teacher: coaching.teacher@fairyland.local   / Admin@12345
--   Student: coaching.learner@fairyland.local   / Student@123
