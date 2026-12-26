-- =============================================================================
-- Insert admin, teacher, and coaching student login accounts
-- =============================================================================
-- Connect to fairylandb, then run this file.
-- Safe to re-run: existing emails are updated, not duplicated.
--
-- Login:
--   Admin:   coaching.admin@fairyland.local     / Admin@12345
--   Teacher: coaching.teacher@fairyland.local   / Admin@12345
--   Student: coaching.learner@fairyland.local   / Student@123
--
-- Password hashes are BCrypt strength 10, same as the other local seed accounts.
-- Student type COACHING is required for the coaching app login.
-- =============================================================================

BEGIN;

INSERT INTO users (
  id, public_id, email, password_hash, full_name, phone, role, student_type, active, created_at
) VALUES
  (
    'a1000000-0000-4000-8000-000000000001',
    'USR-2026-0031',
    'coaching.admin@fairyland.local',
    '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi',
    'Coaching Admin',
    '9000003001',
    'ADMIN',
    NULL,
    true,
    now()
  ),
  (
    'a1000000-0000-4000-8000-000000000002',
    'USR-2026-0032',
    'coaching.teacher@fairyland.local',
    '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi',
    'Coaching Teacher',
    '9000003002',
    'TEACHER',
    NULL,
    true,
    now()
  ),
  (
    'a1000000-0000-4000-8000-000000000003',
    'USR-2026-0033',
    'coaching.learner@fairyland.local',
    '$2a$10$h5gZHgSo2LKUlwxRJPwexuYQpn7UKxZ/71eVpORJCyW.GdcccST4G',
    'Coaching Learner',
    '9000003003',
    'STUDENT',
    'COACHING',
    true,
    now()
  )
ON CONFLICT (email) DO UPDATE SET
  public_id = COALESCE(users.public_id, EXCLUDED.public_id),
  password_hash = EXCLUDED.password_hash,
  full_name = EXCLUDED.full_name,
  phone = EXCLUDED.phone,
  role = EXCLUDED.role,
  student_type = EXCLUDED.student_type,
  active = true;

INSERT INTO teacher_onboarding (
  id, full_name, phone, qualification, highest_qualification, joining_date, contract_type, teacher_code, user_id
)
SELECT
  'a1000000-0000-4000-8000-000000000012',
  'Coaching Teacher',
  '9000003002',
  'M.Sc. Mathematics',
  'M.Sc. Mathematics',
  CURRENT_DATE,
  'PERMANENT',
  'TCH-COACH-01',
  users.id
FROM users
WHERE users.email = 'coaching.teacher@fairyland.local'
  AND NOT EXISTS (
    SELECT 1 FROM teacher_onboarding t
    WHERE t.user_id = users.id OR t.teacher_code = 'TCH-COACH-01'
  );

INSERT INTO students (
  id, student_code, user_id, username, full_name, date_of_birth, gender, email, phone,
  address, city, state_name, pin_code, account_status, created_at
)
SELECT
  'a1000000-0000-4000-8000-000000000013',
  'COACH-STU-01',
  users.id,
  'coaching.learner',
  'Coaching Learner',
  '2010-06-15',
  'Female',
  'coaching.learner@fairyland.local',
  '9000003003',
  '21 Coaching Lane',
  'Jaipur',
  'Rajasthan',
  '302001',
  'ACTIVE',
  now()
FROM users
WHERE users.email = 'coaching.learner@fairyland.local'
  AND NOT EXISTS (
    SELECT 1 FROM students s
    WHERE s.user_id = users.id
       OR s.student_code = 'COACH-STU-01'
       OR s.username = 'coaching.learner'
  );

SELECT setval(
  'user_public_id_seq',
  GREATEST(
    (SELECT last_value FROM user_public_id_seq),
    33
  )
);

COMMIT;

-- Check the inserted accounts
SELECT email, phone, public_id, full_name, role, student_type, active
FROM users
WHERE email IN (
  'coaching.admin@fairyland.local',
  'coaching.teacher@fairyland.local',
  'coaching.learner@fairyland.local'
)
ORDER BY role, email;
