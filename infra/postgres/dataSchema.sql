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

\connect fairylandb

\set ON_ERROR_STOP on

-- BCrypt hash for plaintext password "Admin@12345" (Spring BCrypt strength 10)
\set demo_pwd_hash '$2a$10$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi'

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
  ('d1000000-0000-4000-8000-000000000001', 'demo.admin@fairyland.local',   :'demo_pwd_hash', 'Demo Admin',    '9000000001', 'ADMIN',   true, now()),
  ('d1000001-0000-4000-8000-000000000001', 'demo.teacher1@fairyland.local', :'demo_pwd_hash', 'Anita Sharma',  '9000000101', 'TEACHER', true, now()),
  ('d1000001-0000-4000-8000-000000000002', 'demo.teacher2@fairyland.local', :'demo_pwd_hash', 'Rahul Verma',   '9000000102', 'TEACHER', true, now()),
  ('d1000001-0000-4000-8000-000000000003', 'demo.teacher3@fairyland.local', :'demo_pwd_hash', 'Priya Nair',    '9000000103', 'TEACHER', true, now()),
  ('d2000001-0000-4000-8000-000000000001', 'demo.student01@fairyland.local', :'demo_pwd_hash', 'Aarav Singh',   '9000001001', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000002', 'demo.student02@fairyland.local', :'demo_pwd_hash', 'Diya Patel',    '9000001002', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000003', 'demo.student03@fairyland.local', :'demo_pwd_hash', 'Vihaan Gupta',  '9000001003', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000004', 'demo.student04@fairyland.local', :'demo_pwd_hash', 'Ananya Reddy',  '9000001004', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000005', 'demo.student05@fairyland.local', :'demo_pwd_hash', 'Arjun Mehta',    '9000001005', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000006', 'demo.student06@fairyland.local', :'demo_pwd_hash', 'Isha Joshi',    '9000001006', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000007', 'demo.student07@fairyland.local', :'demo_pwd_hash', 'Kabir Khan',    '9000001007', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000008', 'demo.student08@fairyland.local', :'demo_pwd_hash', 'Meera Iyer',    '9000001008', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000009', 'demo.student09@fairyland.local', :'demo_pwd_hash', 'Rohan Das',     '9000001009', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000010', 'demo.student10@fairyland.local', :'demo_pwd_hash', 'Sara Thomas',   '9000001010', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000011', 'demo.student11@fairyland.local', :'demo_pwd_hash', 'Yash Malhotra', '9000001011', 'STUDENT', true, now()),
  ('d2000001-0000-4000-8000-000000000012', 'demo.student12@fairyland.local', :'demo_pwd_hash', 'Zara Sheikh',   '9000001012', 'STUDENT', true, now());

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

\echo '--- Demo data loaded (dataSchema.sql) ---'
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
