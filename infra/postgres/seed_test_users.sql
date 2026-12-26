-- Test login accounts. Safe to re-run.
-- Passwords:
--   admin / demo accounts: Admin@12345
--   school and coaching students: Student@123

INSERT INTO users (id, public_id, email, password_hash, full_name, phone, role, student_type, active, created_at)
VALUES
  ('935c362a-93bc-46c4-a049-5de3badec42b', 'USR-2026-0001', 'admin@fairyland.local',
   '$2a$10$NGcnjGcGH3fdQfpp1k3vcemUaQ5zNlTZZyd0/lzBC14EwShZf/TIi', 'Fairyland Super Admin', NULL, 'SUPER_ADMIN', NULL, true, now()),
  ('c1000000-0000-4000-8000-000000000101', 'USR-2026-0007', 'school.student@fairyland.local',
   '$2a$10$h5gZHgSo2LKUlwxRJPwexuYQpn7UKxZ/71eVpORJCyW.GdcccST4G', 'School Student', '9000002101', 'STUDENT', 'SCHOOL', true, now()),
  ('c1000000-0000-4000-8000-000000000201', 'USR-2026-0008', 'coaching.student@fairyland.local',
   '$2a$10$h5gZHgSo2LKUlwxRJPwexuYQpn7UKxZ/71eVpORJCyW.GdcccST4G', 'Coaching Student', '9000002201', 'STUDENT', 'COACHING', true, now())
ON CONFLICT (email) DO UPDATE SET
  public_id = COALESCE(users.public_id, EXCLUDED.public_id),
  full_name = EXCLUDED.full_name,
  phone = EXCLUDED.phone,
  role = EXCLUDED.role,
  student_type = EXCLUDED.student_type,
  active = true;

UPDATE users SET student_type = 'SCHOOL'
WHERE email IN ('asha.verma@fairyland.local', 'kabir.singh@fairyland.local', 'azherkhan061@gmail.com', 'isha.kapoor@fairyland.local')
  AND role = 'STUDENT'
  AND (student_type IS NULL OR student_type <> 'SCHOOL');

UPDATE users SET student_type = 'COACHING'
WHERE email = 'class.student@fairyland.local'
  AND role = 'STUDENT'
  AND (student_type IS NULL OR student_type <> 'COACHING');

UPDATE users
SET public_id = 'USR-' || to_char(CURRENT_DATE, 'YYYY') || '-' || lpad(nextval('user_public_id_seq')::text, 4, '0')
WHERE public_id IS NULL OR btrim(public_id) = '';
