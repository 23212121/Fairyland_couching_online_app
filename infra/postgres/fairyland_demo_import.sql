-- =============================================================================
-- Fairyland PostgreSQL demo data import
-- =============================================================================
-- Run AFTER fairyland_import.sql, while connected to fairylandb.
-- Includes demo school data plus local test accounts, catalog, and portal rows.
-- Demo password for demo.*@fairyland.local accounts: Admin@12345
--
-- psql:
--   psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_demo_import.sql
-- =============================================================================
-- dataSchema.sql
-- Demo INSERT data for tables defined in schema.sql (school + student management focus).
-- Safe to re-run: removes prior rows tagged with demo emails / demo class codes first.
--
-- Demo logins (demo.*@fairyland.local): password Admin@12345 (same BCrypt as seeded super admin)
-- (BCrypt strength 10, compatible with Spring Security BCryptPasswordEncoder)
--
-- Fresh database (Docker):
--   Loaded automatically if 03-dataSchema.sql is mounted in docker-entrypoint-initdb.d
--
-- Existing database:
--   psql -U fairyland -d fairylandb -f infra/postgres/dataSchema.sql
--   Get-Content infra\postgres\dataSchema.sql | psql -h localhost -p 15432 -U fairyland -d fairylandb



-- BCrypt hash for plaintext password "Admin@12345" (Spring BCrypt strength 10)

BEGIN;

-- ---------------------------------------------------------------------------
-- Cleanup (demo-tagged rows only)
-- ---------------------------------------------------------------------------
DELETE FROM school_section_enrollments e
USING school_grade_sections s, school_grade_classes c
WHERE e.section_id = s.id AND s.class_id = c.id AND c.code IN ('DEMO-CLS-11', 'DEMO-CLS-12');

DELETE FROM school_section_subject_teachers st
USING school_grade_sections s, school_grade_classes c
WHERE st.section_id = s.id AND s.class_id = c.id AND c.code IN ('DEMO-CLS-11', 'DEMO-CLS-12');

DELETE FROM school_grade_subjects sub
USING school_grade_classes c
WHERE sub.class_id = c.id AND c.code IN ('DEMO-CLS-11', 'DEMO-CLS-12');

DELETE FROM school_grade_sections sec
USING school_grade_classes c
WHERE sec.class_id = c.id AND c.code IN ('DEMO-CLS-11', 'DEMO-CLS-12');

DELETE FROM school_grade_classes WHERE code IN ('DEMO-CLS-11', 'DEMO-CLS-12');

DELETE FROM app_menus WHERE id IN (
  'b3000000-0000-4000-8000-000000000021'::uuid,
  'b3000000-0000-4000-8000-000000000022'::uuid,
  'b3000000-0000-4000-8000-000000000023'::uuid,
  'b3000000-0000-4000-8000-000000000031'::uuid,
  'b3000000-0000-4000-8000-000000000032'::uuid,
  'b3000000-0000-4000-8000-000000000033'::uuid
);
DELETE FROM app_menus WHERE id IN (
  'b3000000-0000-4000-8000-000000000011'::uuid,
  'b3000000-0000-4000-8000-000000000012'::uuid
);

DELETE FROM student_fee_accounts WHERE student_id IN (
  SELECT id FROM students WHERE student_code LIKE 'DEMO-STU-%'
);
DELETE FROM student_enrollments WHERE student_id IN (
  SELECT id FROM students WHERE student_code LIKE 'DEMO-STU-%'
);
DELETE FROM student_guardians WHERE student_id IN (
  SELECT id FROM students WHERE student_code LIKE 'DEMO-STU-%'
);
DELETE FROM students WHERE student_code LIKE 'DEMO-STU-%';

DELETE FROM teacher_onboarding WHERE teacher_code LIKE 'DEMO-TCH-%';

DELETE FROM users WHERE email LIKE 'demo.%@fairyland.local' OR email LIKE '%@demo.fairyland.local';

-- ---------------------------------------------------------------------------
-- Demo users (login accounts)
-- ---------------------------------------------------------------------------
INSERT INTO users (id, email, password_hash, full_name, phone, role, active, created_at) VALUES
  ('d1000000-0000-4000-8000-000000000001', 'demo.admin@fairyland.local',   '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Demo Admin',    '9000000001', 'ADMIN',   true, now()),
  ('d1000001-0000-4000-8000-000000000001', 'demo.teacher1@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Anita Sharma',  '9000000101', 'TEACHER', true, now()),
  ('d1000001-0000-4000-8000-000000000002', 'demo.teacher2@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Rahul Verma',   '9000000102', 'TEACHER', true, now()),
  ('d1000001-0000-4000-8000-000000000003', 'demo.teacher3@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Priya Nair',    '9000000103', 'TEACHER', true, now()),
  ('d2000001-0000-4000-8000-000000000001', 'demo.student01@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Aarav Singh',   '9000001001', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000002', 'demo.student02@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Diya Patel',    '9000001002', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000003', 'demo.student03@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Vihaan Gupta',  '9000001003', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000004', 'demo.student04@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Ananya Reddy',  '9000001004', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000005', 'demo.student05@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Arjun Mehta',    '9000001005', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000006', 'demo.student06@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Isha Joshi',    '9000001006', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000007', 'demo.student07@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Kabir Khan',    '9000001007', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000008', 'demo.student08@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Meera Iyer',    '9000001008', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000009', 'demo.student09@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Rohan Das',     '9000001009', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000010', 'demo.student10@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Sara Thomas',   '9000001010', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000011', 'demo.student11@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Yash Malhotra', '9000001011', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000012', 'demo.student12@fairyland.local', '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi', 'Zara Sheikh',   '9000001012', 'STUDENT', true, now());

-- ---------------------------------------------------------------------------
-- Student management profiles (students / guardians / enrollments / fees)
-- ---------------------------------------------------------------------------
INSERT INTO students (
  id, student_code, user_id, username, full_name, date_of_birth, gender, email, phone,
  address, city, state_name, pin_code, account_status, created_at
) VALUES
  ('e2000001-0000-4000-8000-000000000001', 'DEMO-STU-01', 'd2000001-0000-4000-8000-000000000001', 'demo.student01', 'Aarav Singh',   '2010-04-12', 'Male',   'demo.student01@fairyland.local', '9000001001', '12 MG Road', 'Jaipur', 'Rajasthan', '302001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000002', 'DEMO-STU-02', 'd2000001-0000-4000-8000-000000000002', 'demo.student02', 'Diya Patel',    '2010-08-03', 'Female', 'demo.student02@fairyland.local', '9000001002', '45 Park Street', 'Ahmedabad', 'Gujarat', '380001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000003', 'DEMO-STU-03', 'd2000001-0000-4000-8000-000000000003', 'demo.student03', 'Vihaan Gupta',  '2009-11-21', 'Male',   'demo.student03@fairyland.local', '9000001003', '8 Lake View', 'Delhi', 'Delhi', '110001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000004', 'DEMO-STU-04', 'd2000001-0000-4000-8000-000000000004', 'demo.student04', 'Ananya Reddy',  '2010-01-15', 'Female', 'demo.student04@fairyland.local', '9000001004', '22 Residency', 'Hyderabad', 'Telangana', '500001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000005', 'DEMO-STU-05', 'd2000001-0000-4000-8000-000000000005', 'demo.student05', 'Arjun Mehta',   '2009-06-30', 'Male',   'demo.student05@fairyland.local', '9000001005', '3 Hill Road', 'Mumbai', 'Maharashtra', '400001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000006', 'DEMO-STU-06', 'd2000001-0000-4000-8000-000000000006', 'demo.student06', 'Isha Joshi',    '2010-02-18', 'Female', 'demo.student06@fairyland.local', '9000001006', '19 Civil Lines', 'Pune', 'Maharashtra', '411001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000007', 'DEMO-STU-07', 'd2000001-0000-4000-8000-000000000007', 'demo.student07', 'Kabir Khan',    '2008-12-09', 'Male',   'demo.student07@fairyland.local', '9000001007', '7 Mall Road', 'Lucknow', 'Uttar Pradesh', '226001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000008', 'DEMO-STU-08', 'd2000001-0000-4000-8000-000000000008', 'demo.student08', 'Meera Iyer',    '2008-05-25', 'Female', 'demo.student08@fairyland.local', '9000001008', '5 Beach Road', 'Chennai', 'Tamil Nadu', '600001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000009', 'DEMO-STU-09', 'd2000001-0000-4000-8000-000000000009', 'demo.student09', 'Rohan Das',     '2008-09-14', 'Male',   'demo.student09@fairyland.local', '9000001009', '14 Station Road', 'Kolkata', 'West Bengal', '700001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000010', 'DEMO-STU-10', 'd2000001-0000-4000-8000-000000000010', 'demo.student10', 'Sara Thomas',   '2008-03-07', 'Female', 'demo.student10@fairyland.local', '9000001010', '2 Church Street', 'Bengaluru', 'Karnataka', '560001', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000011', 'DEMO-STU-11', 'd2000001-0000-4000-8000-000000000011', 'demo.student11', 'Yash Malhotra', '2008-07-19', 'Male',   'demo.student11@fairyland.local', '9000001011', '9 Sector 15', 'Chandigarh', 'Chandigarh', '160015', 'ACTIVE', now()),
  ('e2000001-0000-4000-8000-000000000012', 'DEMO-STU-12', 'd2000001-0000-4000-8000-000000000012', 'demo.student12', 'Zara Sheikh',   '2008-10-28', 'Female', 'demo.student12@fairyland.local', '9000001012', '11 Ring Road', 'Bhopal', 'Madhya Pradesh', '462001', 'ACTIVE', now());

INSERT INTO student_guardians (id, student_id, full_name, phone, email) VALUES
  ('f2000001-0000-4000-8000-000000000001', 'e2000001-0000-4000-8000-000000000001', 'Rajesh Singh',  '9100001001', 'guardian01@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000002', 'e2000001-0000-4000-8000-000000000002', 'Kavita Patel',  '9100001002', 'guardian02@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000003', 'e2000001-0000-4000-8000-000000000003', 'Sunil Gupta',   '9100001003', 'guardian03@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000004', 'e2000001-0000-4000-8000-000000000004', 'Lakshmi Reddy', '9100001004', 'guardian04@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000005', 'e2000001-0000-4000-8000-000000000005', 'Amit Mehta',    '9100001005', 'guardian05@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000006', 'e2000001-0000-4000-8000-000000000006', 'Neha Joshi',    '9100001006', 'guardian06@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000007', 'e2000001-0000-4000-8000-000000000007', 'Imran Khan',    '9100001007', 'guardian07@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000008', 'e2000001-0000-4000-8000-000000000008', 'Deepa Iyer',    '9100001008', 'guardian08@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000009', 'e2000001-0000-4000-8000-000000000009', 'Manoj Das',     '9100001009', 'guardian09@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000010', 'e2000001-0000-4000-8000-000000000010', 'Susan Thomas',  '9100001010', 'guardian10@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000011', 'e2000001-0000-4000-8000-000000000011', 'Vikram Malhotra','9100001011', 'guardian11@demo.fairyland.local'),
  ('f2000001-0000-4000-8000-000000000012', 'e2000001-0000-4000-8000-000000000012', 'Nadia Sheikh',  '9100001012', 'guardian12@demo.fairyland.local');

INSERT INTO student_enrollments (
  id, student_id, institute, class_name, board, school_name, academic_session, subjects,
  course_name, batch_name, teacher_id, admission_date, course_start, course_end, enrollment_status
) VALUES
  ('a2000001-0000-4000-8000-000000000001', 'e2000001-0000-4000-8000-000000000001', 'Fairyland Coaching', '11', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Physics', 'Foundation XI', '11-A', 'd1000001-0000-4000-8000-000000000001', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000002', 'e2000001-0000-4000-8000-000000000002', 'Fairyland Coaching', '11', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Physics', 'Foundation XI', '11-A', 'd1000001-0000-4000-8000-000000000001', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000003', 'e2000001-0000-4000-8000-000000000003', 'Fairyland Coaching', '11', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Physics', 'Foundation XI', '11-B', 'd1000001-0000-4000-8000-000000000002', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000004', 'e2000001-0000-4000-8000-000000000004', 'Fairyland Coaching', '11', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Physics', 'Foundation XI', '11-B', 'd1000001-0000-4000-8000-000000000002', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000005', 'e2000001-0000-4000-8000-000000000005', 'Fairyland Coaching', '11', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Physics', 'Foundation XI', '11-C', 'd1000001-0000-4000-8000-000000000003', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000006', 'e2000001-0000-4000-8000-000000000006', 'Fairyland Coaching', '11', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Physics', 'Foundation XI', '11-C', 'd1000001-0000-4000-8000-000000000003', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000007', 'e2000001-0000-4000-8000-000000000007', 'Fairyland Coaching', '12', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Chemistry', 'Foundation XII', '12-A', 'd1000001-0000-4000-8000-000000000002', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000008', 'e2000001-0000-4000-8000-000000000008', 'Fairyland Coaching', '12', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Chemistry', 'Foundation XII', '12-A', 'd1000001-0000-4000-8000-000000000002', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000009', 'e2000001-0000-4000-8000-000000000009', 'Fairyland Coaching', '12', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Chemistry', 'Foundation XII', '12-B', 'd1000001-0000-4000-8000-000000000003', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000010', 'e2000001-0000-4000-8000-000000000010', 'Fairyland Coaching', '12', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Chemistry', 'Foundation XII', '12-B', 'd1000001-0000-4000-8000-000000000003', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000011', 'e2000001-0000-4000-8000-000000000011', 'Fairyland Coaching', '12', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Chemistry', 'Foundation XII', '12-C', 'd1000001-0000-4000-8000-000000000001', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE'),
  ('a2000001-0000-4000-8000-000000000012', 'e2000001-0000-4000-8000-000000000012', 'Fairyland Coaching', '12', 'CBSE', 'Fairyland Public School', '2026-27', 'Math, English, Chemistry', 'Foundation XII', '12-C', 'd1000001-0000-4000-8000-000000000001', '2025-04-01', '2025-04-15', '2026-03-31', 'ACTIVE');

INSERT INTO student_fee_accounts (
  id, student_id, total_fee, discount_type, discount_value, net_fee, amount_received, outstanding, payment_status
) VALUES
  ('b2000001-0000-4000-8000-000000000001', 'e2000001-0000-4000-8000-000000000001', 85000, 'AMOUNT', 0, 85000, 85000, 0, 'PAID'),
  ('b2000001-0000-4000-8000-000000000002', 'e2000001-0000-4000-8000-000000000002', 85000, 'PERCENT', 10, 76500, 50000, 26500, 'PARTIAL'),
  ('b2000001-0000-4000-8000-000000000003', 'e2000001-0000-4000-8000-000000000003', 85000, 'AMOUNT', 0, 85000, 85000, 0, 'PAID'),
  ('b2000001-0000-4000-8000-000000000004', 'e2000001-0000-4000-8000-000000000004', 85000, 'AMOUNT', 0, 85000, 0, 85000, 'PENDING'),
  ('b2000001-0000-4000-8000-000000000005', 'e2000001-0000-4000-8000-000000000005', 85000, 'AMOUNT', 5000, 80000, 80000, 0, 'PAID'),
  ('b2000001-0000-4000-8000-000000000006', 'e2000001-0000-4000-8000-000000000006', 85000, 'AMOUNT', 0, 85000, 40000, 45000, 'PARTIAL'),
  ('b2000001-0000-4000-8000-000000000007', 'e2000001-0000-4000-8000-000000000007', 92000, 'AMOUNT', 0, 92000, 92000, 0, 'PAID'),
  ('b2000001-0000-4000-8000-000000000008', 'e2000001-0000-4000-8000-000000000008', 92000, 'AMOUNT', 0, 92000, 60000, 32000, 'PARTIAL'),
  ('b2000001-0000-4000-8000-000000000009', 'e2000001-0000-4000-8000-000000000009', 92000, 'AMOUNT', 0, 92000, 92000, 0, 'PAID'),
  ('b2000001-0000-4000-8000-000000000010', 'e2000001-0000-4000-8000-000000000010', 92000, 'AMOUNT', 0, 92000, 0, 92000, 'PENDING'),
  ('b2000001-0000-4000-8000-000000000011', 'e2000001-0000-4000-8000-000000000011', 92000, 'PERCENT', 5, 87400, 87400, 0, 'PAID'),
  ('b2000001-0000-4000-8000-000000000012', 'e2000001-0000-4000-8000-000000000012', 92000, 'AMOUNT', 0, 92000, 30000, 62000, 'PARTIAL');

INSERT INTO teacher_onboarding (
  id, teacher_code, full_name, phone, qualification, highest_qualification, joining_date, contract_type
) VALUES
  ('a1000001-0000-4000-8000-000000000001', 'DEMO-TCH-01', 'Anita Sharma', '9000000101', 'B.Ed', 'M.Sc Mathematics', '2022-06-01', 'PERMANENT'),
  ('a1000001-0000-4000-8000-000000000002', 'DEMO-TCH-02', 'Rahul Verma',  '9000000102', 'B.Ed', 'M.A English',      '2021-07-15', 'PERMANENT'),
  ('a1000001-0000-4000-8000-000000000003', 'DEMO-TCH-03', 'Priya Nair',   '9000000103', 'B.Ed', 'M.Sc Physics',     '2023-01-10', 'CONTRACT');

-- ---------------------------------------------------------------------------
-- School class catalog: Class 11 / 12 → sections A, B, C → subjects + teachers
-- ---------------------------------------------------------------------------
INSERT INTO school_grade_classes (
  id, academic_year, name, code, description, max_students, status, created_at, updated_at
) VALUES
  ('c1100000-0000-4000-8000-000000000011', '2026-27', 'Class 11', 'DEMO-CLS-11', 'Demo senior secondary — sections A/B/C', 120, 'ACTIVE', now(), now()),
  ('c1200000-0000-4000-8000-000000000012', '2026-27', 'Class 12', 'DEMO-CLS-12', 'Demo senior secondary — sections A/B/C', 120, 'ACTIVE', now(), now());

INSERT INTO school_grade_sections (id, class_id, name, room, max_capacity, class_teacher_id, status) VALUES
  ('c1100001-0000-4000-8000-000000000011', 'c1100000-0000-4000-8000-000000000011', 'A', 'Block-1 / 101', 40, 'd1000001-0000-4000-8000-000000000001', 'ACTIVE'),
  ('c1100002-0000-4000-8000-000000000011', 'c1100000-0000-4000-8000-000000000011', 'B', 'Block-1 / 102', 40, 'd1000001-0000-4000-8000-000000000002', 'ACTIVE'),
  ('c1100003-0000-4000-8000-000000000011', 'c1100000-0000-4000-8000-000000000011', 'C', 'Block-1 / 103', 40, 'd1000001-0000-4000-8000-000000000003', 'ACTIVE'),
  ('c1200001-0000-4000-8000-000000000012', 'c1200000-0000-4000-8000-000000000012', 'A', 'Block-2 / 201', 40, 'd1000001-0000-4000-8000-000000000002', 'ACTIVE'),
  ('c1200002-0000-4000-8000-000000000012', 'c1200000-0000-4000-8000-000000000012', 'B', 'Block-2 / 202', 40, 'd1000001-0000-4000-8000-000000000003', 'ACTIVE'),
  ('c1200003-0000-4000-8000-000000000012', 'c1200000-0000-4000-8000-000000000012', 'C', 'Block-2 / 203', 40, 'd1000001-0000-4000-8000-000000000001', 'ACTIVE');

INSERT INTO school_grade_subjects (id, class_id, subject_name, subject_type, weekly_periods, duration_minutes, max_marks, pass_marks, compulsory) VALUES
  ('a1100001-0000-4000-8000-000000000011', 'c1100000-0000-4000-8000-000000000011', 'Mathematics', 'REGULAR', 6, 40, 100, 33, true),
  ('a1100002-0000-4000-8000-000000000011', 'c1100000-0000-4000-8000-000000000011', 'English',     'REGULAR', 5, 40, 100, 33, true),
  ('a1100003-0000-4000-8000-000000000011', 'c1100000-0000-4000-8000-000000000011', 'Physics',     'REGULAR', 5, 40, 100, 33, true),
  ('a1200001-0000-4000-8000-000000000012', 'c1200000-0000-4000-8000-000000000012', 'Mathematics', 'REGULAR', 6, 40, 100, 33, true),
  ('a1200002-0000-4000-8000-000000000012', 'c1200000-0000-4000-8000-000000000012', 'English',     'REGULAR', 5, 40, 100, 33, true),
  ('a1200003-0000-4000-8000-000000000012', 'c1200000-0000-4000-8000-000000000012', 'Chemistry',   'REGULAR', 5, 40, 100, 33, true);

INSERT INTO school_section_subject_teachers (id, section_id, subject_id, teacher_id) VALUES
  ('a0110001-0000-4000-8000-000000000011', 'c1100001-0000-4000-8000-000000000011', 'a1100001-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000001'),
  ('a0110002-0000-4000-8000-000000000011', 'c1100001-0000-4000-8000-000000000011', 'a1100002-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000002'),
  ('a0110003-0000-4000-8000-000000000011', 'c1100001-0000-4000-8000-000000000011', 'a1100003-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000003'),
  ('a0110004-0000-4000-8000-000000000011', 'c1100002-0000-4000-8000-000000000011', 'a1100001-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000002'),
  ('a0110005-0000-4000-8000-000000000011', 'c1100002-0000-4000-8000-000000000011', 'a1100002-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000003'),
  ('a0110006-0000-4000-8000-000000000011', 'c1100002-0000-4000-8000-000000000011', 'a1100003-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000001'),
  ('a0110007-0000-4000-8000-000000000011', 'c1100003-0000-4000-8000-000000000011', 'a1100001-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000003'),
  ('a0110008-0000-4000-8000-000000000011', 'c1100003-0000-4000-8000-000000000011', 'a1100002-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000001'),
  ('a0110009-0000-4000-8000-000000000011', 'c1100003-0000-4000-8000-000000000011', 'a1100003-0000-4000-8000-000000000011', 'd1000001-0000-4000-8000-000000000002'),
  ('a0120001-0000-4000-8000-000000000012', 'c1200001-0000-4000-8000-000000000012', 'a1200001-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000001'),
  ('a0120002-0000-4000-8000-000000000012', 'c1200001-0000-4000-8000-000000000012', 'a1200002-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000002'),
  ('a0120003-0000-4000-8000-000000000012', 'c1200001-0000-4000-8000-000000000012', 'a1200003-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000003'),
  ('a0120004-0000-4000-8000-000000000012', 'c1200002-0000-4000-8000-000000000012', 'a1200001-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000002'),
  ('a0120005-0000-4000-8000-000000000012', 'c1200002-0000-4000-8000-000000000012', 'a1200002-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000003'),
  ('a0120006-0000-4000-8000-000000000012', 'c1200002-0000-4000-8000-000000000012', 'a1200003-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000001'),
  ('a0120007-0000-4000-8000-000000000012', 'c1200003-0000-4000-8000-000000000012', 'a1200001-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000003'),
  ('a0120008-0000-4000-8000-000000000012', 'c1200003-0000-4000-8000-000000000012', 'a1200002-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000001'),
  ('a0120009-0000-4000-8000-000000000012', 'c1200003-0000-4000-8000-000000000012', 'a1200003-0000-4000-8000-000000000012', 'd1000001-0000-4000-8000-000000000002');

-- Class 11 enrollments (students 1–6); Class 12 enrollments (students 7–12)
INSERT INTO school_section_enrollments (id, section_id, student_user_id, status, enrolled_at) VALUES
  ('ee110001-0000-4000-8000-000000000011', 'c1100001-0000-4000-8000-000000000011', 'd2000001-0000-4000-8000-000000000001', 'ACTIVE', '2025-04-01'),
  ('ee110002-0000-4000-8000-000000000011', 'c1100001-0000-4000-8000-000000000011', 'd2000001-0000-4000-8000-000000000002', 'ACTIVE', '2025-04-01'),
  ('ee110003-0000-4000-8000-000000000011', 'c1100002-0000-4000-8000-000000000011', 'd2000001-0000-4000-8000-000000000003', 'ACTIVE', '2025-04-01'),
  ('ee110004-0000-4000-8000-000000000011', 'c1100002-0000-4000-8000-000000000011', 'd2000001-0000-4000-8000-000000000004', 'ACTIVE', '2025-04-01'),
  ('ee110005-0000-4000-8000-000000000011', 'c1100003-0000-4000-8000-000000000011', 'd2000001-0000-4000-8000-000000000005', 'ACTIVE', '2025-04-01'),
  ('ee110006-0000-4000-8000-000000000011', 'c1100003-0000-4000-8000-000000000011', 'd2000001-0000-4000-8000-000000000006', 'ACTIVE', '2025-04-01'),
  ('ee120001-0000-4000-8000-000000000012', 'c1200001-0000-4000-8000-000000000012', 'd2000001-0000-4000-8000-000000000007', 'ACTIVE', '2025-04-01'),
  ('ee120002-0000-4000-8000-000000000012', 'c1200001-0000-4000-8000-000000000012', 'd2000001-0000-4000-8000-000000000008', 'ACTIVE', '2025-04-01'),
  ('ee120003-0000-4000-8000-000000000012', 'c1200002-0000-4000-8000-000000000012', 'd2000001-0000-4000-8000-000000000009', 'ACTIVE', '2025-04-01'),
  ('ee120004-0000-4000-8000-000000000012', 'c1200002-0000-4000-8000-000000000012', 'd2000001-0000-4000-8000-000000000010', 'ACTIVE', '2025-04-01'),
  ('ee120005-0000-4000-8000-000000000012', 'c1200003-0000-4000-8000-000000000012', 'd2000001-0000-4000-8000-000000000011', 'ACTIVE', '2025-04-01'),
  ('ee120006-0000-4000-8000-000000000012', 'c1200003-0000-4000-8000-000000000012', 'd2000001-0000-4000-8000-000000000012', 'ACTIVE', '2025-04-01');

-- ---------------------------------------------------------------------------
-- School sidebar navigation (SCHOOL_NAV): Class 11/12 → sections
-- ---------------------------------------------------------------------------
INSERT INTO app_menus (
  id, parent_id, name, description, class_name, show_description, sort_order, depth, path_label,
  s3_prefix, bucket, s3_location, created_by, created_at, updated_at, route_path
) VALUES
  (
    'b3000000-0000-4000-8000-000000000011', NULL, 'DEMO Class 11', 'Demo navigation root', 'SCHOOL_NAV', false, 1, 0, 'DEMO Class 11',
    'menus/b3000000-0000-4000-8000-000000000011/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000011/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/sections?classId=c1100000-0000-4000-8000-000000000011'
  ),
  (
    'b3000000-0000-4000-8000-000000000012', NULL, 'DEMO Class 12', 'Demo navigation root', 'SCHOOL_NAV', false, 2, 0, 'DEMO Class 12',
    'menus/b3000000-0000-4000-8000-000000000012/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000012/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/sections?classId=c1200000-0000-4000-8000-000000000012'
  ),
  (
    'b3000000-0000-4000-8000-000000000021', 'b3000000-0000-4000-8000-000000000011', 'Section 11A', NULL, 'SCHOOL_NAV', false, 1, 1, 'Class 11 / Section 11A',
    'menus/b3000000-0000-4000-8000-000000000021/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000021/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/students?classId=c1100000-0000-4000-8000-000000000011&sectionId=c1100001-0000-4000-8000-000000000011'
  ),
  (
    'b3000000-0000-4000-8000-000000000022', 'b3000000-0000-4000-8000-000000000011', 'Section 11B', NULL, 'SCHOOL_NAV', false, 2, 1, 'Class 11 / Section 11B',
    'menus/b3000000-0000-4000-8000-000000000022/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000022/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/students?classId=c1100000-0000-4000-8000-000000000011&sectionId=c1100002-0000-4000-8000-000000000011'
  ),
  (
    'b3000000-0000-4000-8000-000000000023', 'b3000000-0000-4000-8000-000000000011', 'Section 11C', NULL, 'SCHOOL_NAV', false, 3, 1, 'Class 11 / Section 11C',
    'menus/b3000000-0000-4000-8000-000000000023/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000023/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/students?classId=c1100000-0000-4000-8000-000000000011&sectionId=c1100003-0000-4000-8000-000000000011'
  ),
  (
    'b3000000-0000-4000-8000-000000000031', 'b3000000-0000-4000-8000-000000000012', 'Section 12A', NULL, 'SCHOOL_NAV', false, 1, 1, 'Class 12 / Section 12A',
    'menus/b3000000-0000-4000-8000-000000000031/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000031/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/students?classId=c1200000-0000-4000-8000-000000000012&sectionId=c1200001-0000-4000-8000-000000000012'
  ),
  (
    'b3000000-0000-4000-8000-000000000032', 'b3000000-0000-4000-8000-000000000012', 'Section 12B', NULL, 'SCHOOL_NAV', false, 2, 1, 'Class 12 / Section 12B',
    'menus/b3000000-0000-4000-8000-000000000032/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000032/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/students?classId=c1200000-0000-4000-8000-000000000012&sectionId=c1200002-0000-4000-8000-000000000012'
  ),
  (
    'b3000000-0000-4000-8000-000000000033', 'b3000000-0000-4000-8000-000000000012', 'Section 12C', NULL, 'SCHOOL_NAV', false, 3, 1, 'Class 12 / Section 12C',
    'menus/b3000000-0000-4000-8000-000000000033/', 'demo-bucket', 's3://demo-bucket/menus/b3000000-0000-4000-8000-000000000033/',
    'd1000000-0000-4000-8000-000000000001', now(), now(),
    '/school/manage/classes/students?classId=c1200000-0000-4000-8000-000000000012&sectionId=c1200003-0000-4000-8000-000000000012'
  );

SELECT setval('student_code_seq', GREATEST((SELECT last_value FROM student_code_seq), 200));

COMMIT;

SELECT 'users' AS entity, count(*) AS rows FROM users WHERE email LIKE 'demo.%@fairyland.local'
UNION ALL
SELECT 'students', count(*) FROM students WHERE student_code LIKE 'DEMO-STU-%'
UNION ALL
SELECT 'school_classes', count(*) FROM school_grade_classes WHERE code LIKE 'DEMO-CLS-%'
UNION ALL
SELECT 'sections', count(*) FROM school_grade_sections s JOIN school_grade_classes c ON c.id = s.class_id WHERE c.code LIKE 'DEMO-CLS-%'
UNION ALL
SELECT 'section_enrollments', count(*) FROM school_section_enrollments e
  JOIN school_grade_sections s ON s.id = e.section_id
  JOIN school_grade_classes c ON c.id = s.class_id WHERE c.code LIKE 'DEMO-CLS-%'
UNION ALL
SELECT 'school_nav_menus', count(*) FROM app_menus WHERE class_name = 'SCHOOL_NAV';

-- Combined Fairyland test and default INSERT data. Safe to re-run.
-- Fresh Docker volumes load this after schema and dataSchema.
-- Existing database:
--   .\infra\postgres\process_test_data.ps1



-- >>> seed_defaults.sql
-- Application default rows. Safe to re-run.
-- Menu rights and HRM leave policies used to be inserted from Java.

INSERT INTO menu_rights (id, menu_key, menu_name, assigned, sort_order)
SELECT gen_random_uuid(), v.menu_key, v.menu_name, 1, v.sort_order
FROM (
  VALUES
    ('upload', 'Upload', 10),
    ('watch_videos', 'Watch videos', 11),
    ('upload_video', 'Upload video', 12),
    ('study_menus', 'Study menus', 20),
    ('syllabus', 'Syllabus', 25),
    ('downloads', 'Downloads', 30),
    ('saved', 'Saved Items', 40),
    ('plus', 'Plus', 50),
    ('bookshala', 'Pass Bookshala', 60),
    ('quiz', 'Khelo Quiz', 70),
    ('create_test', 'Create Test', 80),
    ('give_test', 'Give test', 90),
    ('ask_doubt', 'Ask Doubt', 100),
    ('wishlist', 'Wishlist', 110),
    ('omr', 'Digital OMR', 120),
    ('helpdesk', 'Helpdesk', 130),
    ('scan', 'Scan QR code', 140),
    ('settings', 'Settings', 150),
    ('hrm', 'HRM', 155),
    ('hrm_manage', 'HRM manage', 156),
    ('leave_admin_override', 'LEAVE_ADMIN_OVERRIDE', 157),
    ('school_manage', 'School manage', 160),
    ('school_dashboard', 'School manage dashboard', 161),
    ('school_attendance', 'School attendance', 162),
    ('school_exams', 'School exams', 163),
    ('school_finance', 'School finance', 164),
    ('school_reports', 'School reports', 165),
    ('teacher', 'Teacher', 170),
    ('teacher_onboard', 'Teacher onboard', 180),
    ('student', 'Student', 190),
    ('student_admission', 'Student admission', 200),
    ('student_board', 'Student board', 205),
    ('menu_rights', 'Rights', 210)
) AS v(menu_key, menu_name, sort_order)
WHERE NOT EXISTS (
  SELECT 1 FROM menu_rights r WHERE r.menu_key = v.menu_key
);

INSERT INTO hrm_leave_policies (id, name, days, sort_order)
SELECT gen_random_uuid(), v.name, v.days, v.sort_order
FROM (
  VALUES
    ('Casual', 12, 10),
    ('Sick', 8, 20),
    ('Earned', 15, 30),
    ('Compensatory', 6, 40),
    ('Paternity', 15, 50),
    ('Maternity', 90, 60)
) AS v(name, days, sort_order)
WHERE NOT EXISTS (
  SELECT 1 FROM hrm_leave_policies p WHERE p.name = v.name
);

-- >>> seed_test_users.sql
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

-- >>> seed_catalog.sql
-- Coaching catalog test data. Safe to re-run.
-- Requires seed_test_users.sql and at least one TEACHER row.

WITH admin AS (
  SELECT id
  FROM users
  WHERE role IN ('SUPER_ADMIN', 'ADMIN') AND active = true
  ORDER BY CASE WHEN role = 'SUPER_ADMIN' THEN 0 ELSE 1 END, created_at
  LIMIT 1
)
INSERT INTO catalog_subjects (id, title, description, code, sort_order, published, created_by, created_at)
SELECT v.id, v.title, v.description, v.code, v.sort_order, true, admin.id, now()
FROM (
  VALUES
    ('d1000000-0000-4000-8000-000000000001'::uuid, 'History', 'Main subject available in the coaching app', 'HISTORY', 0),
    ('d1000000-0000-4000-8000-000000000002'::uuid, 'Geography', 'Physical and human geography courses', 'GEOGRAPHY', 1),
    ('d1000000-0000-4000-8000-000000000003'::uuid, 'Science', 'Physics, chemistry and biology courses', 'SCIENCE', 2),
    ('d1000000-0000-4000-8000-000000000004'::uuid, 'Maths', 'Class-wise mathematics courses', 'MATHS', 3)
) AS v(id, title, description, code, sort_order)
CROSS JOIN admin
WHERE NOT EXISTS (
  SELECT 1 FROM catalog_subjects s WHERE s.id = v.id OR lower(s.title) = lower(v.title)
);

WITH admin AS (
  SELECT id
  FROM users
  WHERE role IN ('SUPER_ADMIN', 'ADMIN') AND active = true
  ORDER BY CASE WHEN role = 'SUPER_ADMIN' THEN 0 ELSE 1 END, created_at
  LIMIT 1
)
INSERT INTO courses (
  id, title, description, price_inr, list_price_inr, free, discount_enabled, lifetime,
  validity_days, start_at, end_at, published, created_by, created_at,
  catalog_subject_id, approval_status, banner_url, teacher_display_name, language,
  lecture_count, duration_label
)
SELECT
  v.id, v.title, v.description, v.price, v.price, false, false, false,
  400, now() - interval '1 day', now() + interval '5 years', true, admin.id, now(),
  v.subject_id, 'APPROVED', v.banner, 'History Faculty', 'English',
  v.lectures, '400 days'
FROM (
  VALUES
    ('d1000000-0000-4000-8000-000000000010'::uuid, 'd1000000-0000-4000-8000-000000000001'::uuid,
     'Rajasthan History',
     'Complete Rajasthan History with 15 video lessons across Ancient, Medieval and Modern Rajasthan.',
     499::numeric, 'https://images.unsplash.com/photo-1477587458883-47145ed94245?auto=format&fit=crop&w=1200&q=80', 15),
    ('d1000000-0000-4000-8000-000000000020'::uuid, 'd1000000-0000-4000-8000-000000000001'::uuid,
     'Champaji Movement',
     'Introduction, major events and important leaders of the Champaji Movement.',
     299::numeric, 'https://images.unsplash.com/photo-1524492412676-0e3d3aa5d0f3?auto=format&fit=crop&w=1200&q=80', 10),
    ('d1000000-0000-4000-8000-000000000030'::uuid, 'd1000000-0000-4000-8000-000000000001'::uuid,
     'Begusarai Movement',
     'Background, movement history and results with 20 video lessons.',
     399::numeric, 'https://images.unsplash.com/photo-1524499982521-1ffd58dd89ea?auto=format&fit=crop&w=1200&q=80', 20)
) AS v(id, subject_id, title, description, price, banner, lectures)
CROSS JOIN admin
WHERE NOT EXISTS (SELECT 1 FROM courses c WHERE c.id = v.id);

WITH teacher AS (
  SELECT id
  FROM users
  WHERE role = 'TEACHER' AND active = true
  ORDER BY created_at
  LIMIT 1
)
INSERT INTO course_teachers (id, course_id, teacher_id, subject_id)
SELECT gen_random_uuid(), c.id, teacher.id, NULL
FROM courses c
CROSS JOIN teacher
WHERE c.id IN (
  'd1000000-0000-4000-8000-000000000010'::uuid,
  'd1000000-0000-4000-8000-000000000020'::uuid,
  'd1000000-0000-4000-8000-000000000030'::uuid
)
AND NOT EXISTS (
  SELECT 1 FROM course_teachers t WHERE t.course_id = c.id AND t.teacher_id = teacher.id
);

INSERT INTO course_chapters (id, course_id, title, description, sort_order, created_at)
SELECT v.id, v.course_id, v.title, v.description, v.sort_order, now()
FROM (
  VALUES
    ('d1000000-0000-4000-8000-000000000111'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Ancient Rajasthan', 'Chapter 1 – Ancient Rajasthan', 0),
    ('d1000000-0000-4000-8000-000000000112'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Medieval Rajasthan', 'Chapter 2 – Medieval Rajasthan', 1),
    ('d1000000-0000-4000-8000-000000000113'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Modern Rajasthan', 'Chapter 3 – Modern Rajasthan', 2),
    ('d1000000-0000-4000-8000-000000000121'::uuid, 'd1000000-0000-4000-8000-000000000020'::uuid, 'Introduction', 'Start here', 0),
    ('d1000000-0000-4000-8000-000000000122'::uuid, 'd1000000-0000-4000-8000-000000000020'::uuid, 'Major Events', 'Timeline of the movement', 1),
    ('d1000000-0000-4000-8000-000000000123'::uuid, 'd1000000-0000-4000-8000-000000000020'::uuid, 'Important Leaders', 'People who shaped the movement', 2),
    ('d1000000-0000-4000-8000-000000000131'::uuid, 'd1000000-0000-4000-8000-000000000030'::uuid, 'Background', 'Context of the movement', 0),
    ('d1000000-0000-4000-8000-000000000132'::uuid, 'd1000000-0000-4000-8000-000000000030'::uuid, 'Movement History', 'How it unfolded', 1),
    ('d1000000-0000-4000-8000-000000000133'::uuid, 'd1000000-0000-4000-8000-000000000030'::uuid, 'Results', 'Outcomes and legacy', 2)
) AS v(id, course_id, title, description, sort_order)
WHERE EXISTS (SELECT 1 FROM courses c WHERE c.id = v.course_id)
  AND NOT EXISTS (
    SELECT 1 FROM course_chapters ch WHERE ch.course_id = v.course_id AND lower(ch.title) = lower(v.title)
  );

INSERT INTO course_lessons (
  id, course_id, chapter_id, title, description, source_type, external_url,
  duration_seconds, sequence_no, preview, status, publish_at, created_by, created_at
)
SELECT
  v.id, v.course_id, ch.id, v.title, v.title, 'YOUTUBE',
  'https://www.youtube.com/watch?v=jNQXAC9IVRw',
  v.seconds, v.sequence_no, v.preview, 'PUBLISHED', now(), c.created_by, now()
FROM (
  VALUES
    ('d1000000-0000-4000-8000-000000000211'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Ancient Rajasthan', 'Introduction to Rajasthan History', 0, true, 1530),
    ('d1000000-0000-4000-8000-000000000212'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Ancient Rajasthan', 'Ancient Civilizations', 1, false, 1935),
    ('d1000000-0000-4000-8000-000000000213'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Ancient Rajasthan', 'Major Historical Sites', 2, false, 1720),
    ('d1000000-0000-4000-8000-000000000214'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Ancient Rajasthan', 'Important Dynasties', 3, false, 2120),
    ('d1000000-0000-4000-8000-000000000215'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Medieval Rajasthan', 'Rajput Kingdoms', 4, false, 1680),
    ('d1000000-0000-4000-8000-000000000216'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Medieval Rajasthan', 'Forts and Palaces', 5, false, 1540),
    ('d1000000-0000-4000-8000-000000000217'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Modern Rajasthan', 'Colonial Period', 6, false, 1620),
    ('d1000000-0000-4000-8000-000000000218'::uuid, 'd1000000-0000-4000-8000-000000000010'::uuid, 'Modern Rajasthan', 'Integration of Princely States', 7, false, 1480),
    ('d1000000-0000-4000-8000-000000000221'::uuid, 'd1000000-0000-4000-8000-000000000020'::uuid, 'Introduction', 'What was the Champaji Movement?', 0, true, 840),
    ('d1000000-0000-4000-8000-000000000231'::uuid, 'd1000000-0000-4000-8000-000000000030'::uuid, 'Background', 'Begusarai Movement overview', 0, true, 960)
) AS v(id, course_id, chapter_title, title, sequence_no, preview, seconds)
JOIN courses c ON c.id = v.course_id
JOIN course_chapters ch ON ch.course_id = v.course_id AND lower(ch.title) = lower(v.chapter_title)
WHERE NOT EXISTS (
  SELECT 1 FROM course_lessons l WHERE l.course_id = v.course_id AND lower(l.title) = lower(v.title)
);

INSERT INTO enrollments (id, course_id, student_id, payment_id, enrolled_at, status, activated_at, expires_at)
SELECT gen_random_uuid(), 'd1000000-0000-4000-8000-000000000010'::uuid, student.id, gen_random_uuid(),
       now(), 'ACTIVE', now(), now() + interval '400 days'
FROM users student
WHERE student.email = 'coaching.student@fairyland.local'
  AND EXISTS (SELECT 1 FROM courses c WHERE c.id = 'd1000000-0000-4000-8000-000000000010'::uuid)
  AND NOT EXISTS (
    SELECT 1 FROM enrollments e
    WHERE e.course_id = 'd1000000-0000-4000-8000-000000000010'::uuid
      AND e.student_id = student.id
  );

-- >>> seed_school_student.sql
-- School student portal test data. Safe to re-run.

INSERT INTO school_section_enrollments (id, section_id, student_user_id, status, enrolled_at)
SELECT gen_random_uuid(), 'a0000000-0000-4000-8000-000000000002'::uuid, student.id, 'ACTIVE', CURRENT_DATE
FROM users student
WHERE student.email = 'school.student@fairyland.local'
  AND EXISTS (SELECT 1 FROM school_grade_sections s WHERE s.id = 'a0000000-0000-4000-8000-000000000002'::uuid)
  AND NOT EXISTS (
    SELECT 1 FROM school_section_enrollments e
    WHERE e.section_id = 'a0000000-0000-4000-8000-000000000002'::uuid
      AND e.student_user_id = student.id
  );

INSERT INTO student_fees (id, student_id, month, amount, paid)
SELECT gen_random_uuid(), student.id, v.month, v.amount, v.paid
FROM users student
JOIN (
  VALUES
    ('2026-12', 4500::numeric, true),
    ('2027-01', 4500::numeric, false)
) AS v(month, amount, paid) ON true
WHERE student.email = 'school.student@fairyland.local'
  AND NOT EXISTS (
    SELECT 1 FROM student_fees f WHERE f.student_id = student.id AND f.month = v.month
  );

INSERT INTO staff_attendance (id, person_id, day, present)
SELECT gen_random_uuid(), student.id, v.day, v.present
FROM users student
JOIN (
  VALUES
    (CURRENT_DATE, true),
    (CURRENT_DATE - 1, true),
    (CURRENT_DATE - 2, false),
    (CURRENT_DATE - 3, true),
    (CURRENT_DATE - 4, true)
) AS v(day, present) ON true
WHERE student.email = 'school.student@fairyland.local'
  AND EXTRACT(ISODOW FROM v.day) <= 5
  AND NOT EXISTS (
    SELECT 1 FROM staff_attendance a WHERE a.person_id = student.id AND a.day = v.day
  );

INSERT INTO school_student_notices (
  id, student_user_id, category, title, body, link, reference_id, read, archived, created_at
)
SELECT gen_random_uuid(), student.id, v.category, v.title, v.body, v.link, v.reference_id, false, false, now()
FROM users student
JOIN (
  VALUES
    ('HOMEWORK', 'New homework assigned by Mathematics teacher', 'Complete the algebra worksheet. Submit by tomorrow.', '/school/student/homework', 'seed-hw-1'),
    ('EXAMINATION', 'Tomorrow''s Science examination reminder', 'Science paper starts at 10:00 AM. Bring your admit card.', '/school/student/exams', 'seed-exam-1'),
    ('ATTENDANCE', 'Your attendance was marked Present', 'Today''s attendance has been recorded as Present.', '/school/student/attendance', 'seed-att-1'),
    ('FEES', 'Fee payment is due', 'January 2027 school fees of Rs 4500 are pending.', '/school/student/fees', 'seed-fee-1'),
    ('EVENTS', 'School annual function registration is open', 'Register to take part in the annual day cultural programme.', '/school/student/events', 'seed-event-1'),
    ('ANNOUNCEMENTS', 'Timetable updated', 'Your Science period time has changed this week.', '/school/student/timetable', 'seed-tt-1'),
    ('ACADEMIC', 'Achievement unlocked', 'You were recognised for inter-school quiz participation.', '/school/student/achievements', 'seed-ach-1')
) AS v(category, title, body, link, reference_id) ON true
WHERE student.email = 'school.student@fairyland.local'
  AND NOT EXISTS (
    SELECT 1 FROM school_student_notices n
    WHERE n.student_user_id = student.id AND n.category = v.category AND n.reference_id = v.reference_id
  );

INSERT INTO school_student_leave (
  id, student_user_id, leave_type, from_date, to_date, reason, status, created_at, decided_at
)
SELECT gen_random_uuid(), student.id, 'SICK', CURRENT_DATE - 10, CURRENT_DATE - 9, 'Fever', 'APPROVED', now(), now()
FROM users student
WHERE student.email = 'school.student@fairyland.local'
  AND NOT EXISTS (
    SELECT 1 FROM school_student_leave l
    WHERE l.student_user_id = student.id AND l.from_date = CURRENT_DATE - 10 AND l.leave_type = 'SICK'
  );

INSERT INTO school_calendar_events (id, title, event_date, event_type, audience, description, created_by, created_at)
SELECT gen_random_uuid(), v.title, v.day, v.event_type, 'ALL', v.description, admin.id, now()
FROM (
  VALUES
    ('Science term examination', CURRENT_DATE + 6, 'EXAM', 'Class-wise science paper in the exam hall.'),
    ('Annual day function', CURRENT_DATE + 18, 'EVENT', 'School annual cultural programme. Registration is open.'),
    ('Winter holiday', CURRENT_DATE + 12, 'HOLIDAY', 'School closed for winter break.')
) AS v(title, day, event_type, description)
JOIN users admin ON admin.role IN ('SUPER_ADMIN', 'ADMIN') AND admin.active = true
WHERE NOT EXISTS (
  SELECT 1 FROM school_calendar_events e WHERE e.title = v.title AND e.event_date = v.day
)
AND admin.id = (
  SELECT u.id FROM users u
  WHERE u.role IN ('SUPER_ADMIN', 'ADMIN') AND u.active = true
  ORDER BY CASE WHEN u.role = 'SUPER_ADMIN' THEN 0 ELSE 1 END, u.created_at
  LIMIT 1
);

-- >>> seed_coaching_assessments.sql
-- Coaching course, quiz, and test data. Safe to re-run.
-- Looks up admin, teacher, and coaching student from users.

WITH admin AS (
  SELECT id FROM users
  WHERE role IN ('SUPER_ADMIN', 'ADMIN') AND active = true
  ORDER BY CASE WHEN role = 'SUPER_ADMIN' THEN 0 ELSE 1 END, created_at
  LIMIT 1
)
INSERT INTO courses (
  id, title, description, price_inr, list_price_inr, free, discount_enabled, lifetime,
  validity_days, validity_months, class_name, section_name, subject_code, start_at, end_at,
  published, created_by, created_at
)
SELECT
  'a1000000-0000-4000-8000-000000000010'::uuid,
  'Complete Mathematics – Class 10',
  'Complete mathematics preparation with recorded lectures, live sessions, practice tests and downloadable notes.',
  4000, 5000, false, true, false, 365, 12, 'Class 10', 'All', 'MATH',
  now(), now() + interval '5 years', true, admin.id, now()
FROM admin
WHERE NOT EXISTS (
  SELECT 1 FROM courses c WHERE c.id = 'a1000000-0000-4000-8000-000000000010'::uuid
);

INSERT INTO subjects (id, course_id, title, description, sort_order)
SELECT 'a1000000-0000-4000-8000-000000000011'::uuid,
       'a1000000-0000-4000-8000-000000000010'::uuid,
       'Algebra',
       'Chapter-wise algebra lectures, quizzes and practice tests for Class 10.',
       0
WHERE EXISTS (SELECT 1 FROM courses c WHERE c.id = 'a1000000-0000-4000-8000-000000000010'::uuid)
  AND NOT EXISTS (SELECT 1 FROM subjects s WHERE s.id = 'a1000000-0000-4000-8000-000000000011'::uuid);

INSERT INTO enrollments (id, course_id, student_id, payment_id, enrolled_at, status)
SELECT gen_random_uuid(), 'a1000000-0000-4000-8000-000000000010'::uuid,
       student.id, gen_random_uuid(), now(), 'ACTIVE'
FROM users student
WHERE student.email = 'coaching.student@fairyland.local'
  AND EXISTS (SELECT 1 FROM courses c WHERE c.id = 'a1000000-0000-4000-8000-000000000010'::uuid)
  AND NOT EXISTS (
    SELECT 1 FROM enrollments e
    WHERE e.course_id = 'a1000000-0000-4000-8000-000000000010'::uuid
      AND e.student_id = student.id
  );

WITH teacher AS (
  SELECT id FROM users WHERE role = 'TEACHER' AND active = true ORDER BY created_at LIMIT 1
)
INSERT INTO course_teachers (id, course_id, teacher_id, subject_id)
SELECT gen_random_uuid(),
       'a1000000-0000-4000-8000-000000000010'::uuid,
       teacher.id,
       'a1000000-0000-4000-8000-000000000011'::uuid
FROM teacher
WHERE EXISTS (SELECT 1 FROM courses c WHERE c.id = 'a1000000-0000-4000-8000-000000000010'::uuid)
  AND NOT EXISTS (
    SELECT 1 FROM course_teachers t
    WHERE t.course_id = 'a1000000-0000-4000-8000-000000000010'::uuid
      AND t.teacher_id = teacher.id
  );

WITH teacher AS (
  SELECT id FROM users WHERE role IN ('TEACHER', 'SUPER_ADMIN', 'ADMIN') AND active = true
  ORDER BY CASE WHEN role = 'TEACHER' THEN 0 WHEN role = 'SUPER_ADMIN' THEN 1 ELSE 2 END, created_at
  LIMIT 1
)
INSERT INTO quizzes (id, course_id, subject_id, title, open_at, close_at, time_limit_minutes, created_by, created_at)
SELECT 'b1000000-0000-4000-8000-000000000010'::uuid,
       'a1000000-0000-4000-8000-000000000010'::uuid,
       'a1000000-0000-4000-8000-000000000011'::uuid,
       'Algebra basics', now() - interval '1 day', now() + interval '1 year', 15,
       teacher.id, now()
FROM teacher
WHERE EXISTS (SELECT 1 FROM subjects s WHERE s.id = 'a1000000-0000-4000-8000-000000000011'::uuid)
  AND NOT EXISTS (SELECT 1 FROM quizzes q WHERE q.id = 'b1000000-0000-4000-8000-000000000010'::uuid);

INSERT INTO questions (id, quiz_id, prompt, sort_order)
SELECT v.id, v.quiz_id, v.prompt, v.sort_order
FROM (
  VALUES
    ('b1000000-0000-4000-8000-000000000011'::uuid, 'b1000000-0000-4000-8000-000000000010'::uuid, 'What is the value of x if 2x + 4 = 10?', 0),
    ('b1000000-0000-4000-8000-000000000012'::uuid, 'b1000000-0000-4000-8000-000000000010'::uuid, 'Which of these is a linear equation?', 1),
    ('b1000000-0000-4000-8000-000000000013'::uuid, 'b1000000-0000-4000-8000-000000000010'::uuid, 'The square of 12 is:', 2)
) AS v(id, quiz_id, prompt, sort_order)
WHERE EXISTS (SELECT 1 FROM quizzes q WHERE q.id = v.quiz_id)
  AND NOT EXISTS (SELECT 1 FROM questions qn WHERE qn.id = v.id);

INSERT INTO answer_options (id, question_id, text, correct, sort_order)
SELECT v.id, v.question_id, v.text, v.correct, v.sort_order
FROM (
  VALUES
    ('b1000000-0000-4000-8000-000000000021'::uuid, 'b1000000-0000-4000-8000-000000000011'::uuid, '2', false, 0),
    ('b1000000-0000-4000-8000-000000000022'::uuid, 'b1000000-0000-4000-8000-000000000011'::uuid, '3', true, 1),
    ('b1000000-0000-4000-8000-000000000023'::uuid, 'b1000000-0000-4000-8000-000000000011'::uuid, '6', false, 2),
    ('b1000000-0000-4000-8000-000000000024'::uuid, 'b1000000-0000-4000-8000-000000000011'::uuid, '8', false, 3),
    ('b1000000-0000-4000-8000-000000000025'::uuid, 'b1000000-0000-4000-8000-000000000012'::uuid, 'x^2 + 1 = 0', false, 0),
    ('b1000000-0000-4000-8000-000000000026'::uuid, 'b1000000-0000-4000-8000-000000000012'::uuid, '2x + 3 = 7', true, 1),
    ('b1000000-0000-4000-8000-000000000027'::uuid, 'b1000000-0000-4000-8000-000000000012'::uuid, 'x^3 = 8', false, 2),
    ('b1000000-0000-4000-8000-000000000028'::uuid, 'b1000000-0000-4000-8000-000000000012'::uuid, '1/x = 4', false, 3),
    ('b1000000-0000-4000-8000-000000000029'::uuid, 'b1000000-0000-4000-8000-000000000013'::uuid, '24', false, 0),
    ('b1000000-0000-4000-8000-000000000030'::uuid, 'b1000000-0000-4000-8000-000000000013'::uuid, '112', false, 1),
    ('b1000000-0000-4000-8000-000000000031'::uuid, 'b1000000-0000-4000-8000-000000000013'::uuid, '144', true, 2),
    ('b1000000-0000-4000-8000-000000000032'::uuid, 'b1000000-0000-4000-8000-000000000013'::uuid, '164', false, 3)
) AS v(id, question_id, text, correct, sort_order)
WHERE EXISTS (SELECT 1 FROM questions q WHERE q.id = v.question_id)
  AND NOT EXISTS (SELECT 1 FROM answer_options o WHERE o.id = v.id);

WITH teacher AS (
  SELECT id FROM users WHERE role IN ('TEACHER', 'SUPER_ADMIN', 'ADMIN') AND active = true
  ORDER BY CASE WHEN role = 'TEACHER' THEN 0 WHEN role = 'SUPER_ADMIN' THEN 1 ELSE 2 END, created_at
  LIMIT 1
)
INSERT INTO tests (
  id, name, description, course_id, subject_id, class_name, teacher_id, total_questions, total_marks,
  passing_marks, passing_percent, duration_minutes, negative_marking, negative_marks, max_attempts,
  shuffle_questions, shuffle_answers, show_correct_answers, start_at, end_at, status, created_by, created_at, updated_at
)
SELECT
  'b1000000-0000-4000-8000-000000000040'::uuid,
  'Chapter 4 practice test',
  'Short MCQ test on algebra. Instant score after submit.',
  'a1000000-0000-4000-8000-000000000010'::uuid,
  'a1000000-0000-4000-8000-000000000011'::uuid,
  'Class 10',
  teacher.id,
  3, 15, 6, 40, 20, false, 0, 3, false, false, true,
  now() - interval '1 day', now() + interval '1 year', 'PUBLISHED',
  teacher.id, now(), now()
FROM teacher
WHERE EXISTS (SELECT 1 FROM subjects s WHERE s.id = 'a1000000-0000-4000-8000-000000000011'::uuid)
  AND NOT EXISTS (SELECT 1 FROM tests t WHERE t.id = 'b1000000-0000-4000-8000-000000000040'::uuid);

INSERT INTO test_questions (id, test_id, question_text, answer_type, marks, question_order, evaluation_mode)
SELECT v.id, v.test_id, v.question_text, 'RADIO', 5, v.question_order, 'AUTO'
FROM (
  VALUES
    ('b1000000-0000-4000-8000-000000000041'::uuid, 'b1000000-0000-4000-8000-000000000040'::uuid, 'Solve: 5x = 20. What is x?', 0),
    ('b1000000-0000-4000-8000-000000000042'::uuid, 'b1000000-0000-4000-8000-000000000040'::uuid, 'The coefficient of x in 7x - 3 is:', 1),
    ('b1000000-0000-4000-8000-000000000043'::uuid, 'b1000000-0000-4000-8000-000000000040'::uuid, 'True or false: every linear equation has exactly one solution.', 2)
) AS v(id, test_id, question_text, question_order)
WHERE EXISTS (SELECT 1 FROM tests t WHERE t.id = v.test_id)
  AND NOT EXISTS (SELECT 1 FROM test_questions q WHERE q.id = v.id);

INSERT INTO question_options (id, question_id, option_value, is_correct, option_order)
SELECT v.id, v.question_id, v.option_value, v.is_correct, v.option_order
FROM (
  VALUES
    ('b1000000-0000-4000-8000-000000000051'::uuid, 'b1000000-0000-4000-8000-000000000041'::uuid, '2', false, 0),
    ('b1000000-0000-4000-8000-000000000052'::uuid, 'b1000000-0000-4000-8000-000000000041'::uuid, '4', true, 1),
    ('b1000000-0000-4000-8000-000000000053'::uuid, 'b1000000-0000-4000-8000-000000000041'::uuid, '5', false, 2),
    ('b1000000-0000-4000-8000-000000000054'::uuid, 'b1000000-0000-4000-8000-000000000041'::uuid, '15', false, 3),
    ('b1000000-0000-4000-8000-000000000055'::uuid, 'b1000000-0000-4000-8000-000000000042'::uuid, '3', false, 0),
    ('b1000000-0000-4000-8000-000000000056'::uuid, 'b1000000-0000-4000-8000-000000000042'::uuid, '-3', false, 1),
    ('b1000000-0000-4000-8000-000000000057'::uuid, 'b1000000-0000-4000-8000-000000000042'::uuid, '7', true, 2),
    ('b1000000-0000-4000-8000-000000000058'::uuid, 'b1000000-0000-4000-8000-000000000042'::uuid, 'x', false, 3),
    ('b1000000-0000-4000-8000-000000000059'::uuid, 'b1000000-0000-4000-8000-000000000043'::uuid, 'True', true, 0),
    ('b1000000-0000-4000-8000-000000000060'::uuid, 'b1000000-0000-4000-8000-000000000043'::uuid, 'False', false, 1),
    ('b1000000-0000-4000-8000-000000000061'::uuid, 'b1000000-0000-4000-8000-000000000043'::uuid, 'Only when x is positive', false, 2),
    ('b1000000-0000-4000-8000-000000000062'::uuid, 'b1000000-0000-4000-8000-000000000043'::uuid, 'Cannot say', false, 3)
) AS v(id, question_id, option_value, is_correct, option_order)
WHERE EXISTS (SELECT 1 FROM test_questions q WHERE q.id = v.question_id)
  AND NOT EXISTS (SELECT 1 FROM question_options o WHERE o.id = v.id);

UPDATE enrollments e
SET status = 'ACTIVE'
FROM users student
WHERE student.email = 'coaching.student@fairyland.local'
  AND e.student_id = student.id
  AND (e.status IS NULL OR e.status = '');
