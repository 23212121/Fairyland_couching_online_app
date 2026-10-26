-- schema_query_demo_data.sql
-- TESTING ONLY — demo seed for school class catalog (assign teacher, sections, enrollments).
-- Uses existing rows from `users` (TEACHER / STUDENT). Safe to re-run: removes prior DEMO-10 class first.
--
-- Run (from repo root):
--   docker exec -i fairyland-postgres-1 psql -U fairyland -d fairylandb -f /path/on/container/schema_query_demo_data.sql
-- Or pipe from host:
--   Get-Content infra\postgres\schema_query_demo_data.sql | docker exec -i fairyland-postgres-1 psql -U fairyland -d fairylandb

\connect fairylandb

\set demo_year '2025-26'
\set demo_code 'DEMO-10'

BEGIN;

-- ---------------------------------------------------------------------------
-- Remove previous demo catalog (same academic year + code)
-- ---------------------------------------------------------------------------
DELETE FROM school_section_enrollments e
USING school_grade_sections s, school_grade_classes c
WHERE e.section_id = s.id
  AND s.class_id = c.id
  AND c.academic_year = :'demo_year'
  AND c.code = :'demo_code';

DELETE FROM school_section_subject_teachers st
USING school_grade_sections s, school_grade_classes c
WHERE st.section_id = s.id
  AND s.class_id = c.id
  AND c.academic_year = :'demo_year'
  AND c.code = :'demo_code';

DELETE FROM school_grade_subjects sub
USING school_grade_classes c
WHERE sub.class_id = c.id
  AND c.academic_year = :'demo_year'
  AND c.code = :'demo_code';

DELETE FROM school_grade_sections s
USING school_grade_classes c
WHERE s.class_id = c.id
  AND c.academic_year = :'demo_year'
  AND c.code = :'demo_code';

DELETE FROM school_grade_classes
WHERE academic_year = :'demo_year' AND code = :'demo_code';

-- ---------------------------------------------------------------------------
-- Source teachers & students from live tables
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE demo_teachers ON COMMIT DROP AS
SELECT
  id AS teacher_user_id,
  full_name,
  email,
  row_number() OVER (ORDER BY full_name, email) AS rn
FROM users
WHERE role = 'TEACHER' AND active = true;

CREATE TEMP TABLE demo_students ON COMMIT DROP AS
SELECT
  u.id AS student_user_id,
  coalesce(s.full_name, u.full_name) AS full_name,
  u.email,
  row_number() OVER (ORDER BY coalesce(s.full_name, u.full_name), u.email) AS rn
FROM users u
LEFT JOIN students s ON s.user_id = u.id
WHERE u.role = 'STUDENT' AND u.active = true;

DO $$
DECLARE
  v_class_id uuid := 'a0000000-0000-4000-8000-000000000001';
  v_sec_a uuid := 'a0000000-0000-4000-8000-000000000002';
  v_sec_b uuid := 'a0000000-0000-4000-8000-000000000003';
  v_sub_math uuid := 'a0000000-0000-4000-8000-000000000010';
  v_sub_eng uuid := 'a0000000-0000-4000-8000-000000000011';
  v_sub_sci uuid := 'a0000000-0000-4000-8000-000000000012';
  v_teacher_count int;
  v_student_count int;
  v_teach_a uuid;
  v_teach_b uuid;
BEGIN
  SELECT count(*) INTO v_teacher_count FROM demo_teachers;
  SELECT count(*) INTO v_student_count FROM demo_students;

  IF v_teacher_count < 1 THEN
    RAISE EXCEPTION 'No active TEACHER users found in users table. Create teachers first.';
  END IF;
  IF v_student_count < 1 THEN
    RAISE EXCEPTION 'No active STUDENT users found in users table. Create students first.';
  END IF;

  SELECT teacher_user_id INTO v_teach_a FROM demo_teachers WHERE rn = 1;
  SELECT teacher_user_id INTO v_teach_b FROM demo_teachers WHERE rn = least(2, v_teacher_count);

  INSERT INTO school_grade_classes (
    id, academic_year, name, code, description, max_students, status, created_at, updated_at
  ) VALUES (
    v_class_id,
    '2025-26',
    'Grade 10 (Demo)',
    'DEMO-10',
    'Auto-seeded for testing class teachers, subject teachers, and enrollments.',
    150,
    'ACTIVE',
    now(),
    now()
  );

  INSERT INTO school_grade_sections (id, class_id, name, room, max_capacity, class_teacher_id, status)
  VALUES
    (v_sec_a, v_class_id, 'A', 'Demo-101', 40, v_teach_a, 'ACTIVE'),
    (v_sec_b, v_class_id, 'B', 'Demo-102', 40, v_teach_b, 'ACTIVE');

  INSERT INTO school_grade_subjects (id, class_id, subject_name, weekly_periods, max_marks, pass_marks, compulsory)
  VALUES
    (v_sub_math, v_class_id, 'Mathematics', 6, 100, 33, true),
    (v_sub_eng, v_class_id, 'English', 5, 100, 33, true),
    (v_sub_sci, v_class_id, 'Science', 5, 100, 33, true);

  -- Subject teachers: rotate through available teachers per section × subject
  INSERT INTO school_section_subject_teachers (id, section_id, subject_id, teacher_id)
  SELECT
    gen_random_uuid(),
    sec.section_id,
    sub.subject_id,
    t.teacher_user_id
  FROM (VALUES (v_sec_a), (v_sec_b)) AS sec(section_id)
  CROSS JOIN (VALUES (v_sub_math, 1), (v_sub_eng, 2), (v_sub_sci, 3)) AS sub(subject_id, sub_ord)
  JOIN demo_teachers t
    ON t.rn = ((sub.sub_ord + CASE sec.section_id WHEN v_sec_a THEN 0 ELSE 1 END - 1) % v_teacher_count) + 1;

  -- Enroll students: odd → section A, even → section B (one section per student per year)
  INSERT INTO school_section_enrollments (id, section_id, student_user_id, status, enrolled_at)
  SELECT
    gen_random_uuid(),
    CASE WHEN s.rn % 2 = 1 THEN v_sec_a ELSE v_sec_b END,
    s.student_user_id,
    'ACTIVE',
    CURRENT_DATE
  FROM demo_students s;
END $$;

COMMIT;

-- ---------------------------------------------------------------------------
-- Summary (for verification in psql)
-- ---------------------------------------------------------------------------
\echo '--- Demo catalog summary ---'

SELECT c.academic_year, c.name, c.code, c.status
FROM school_grade_classes c
WHERE c.code = 'DEMO-10' AND c.academic_year = '2025-26';

SELECT s.name AS section, s.room, u.full_name AS class_teacher
FROM school_grade_sections s
JOIN school_grade_classes c ON c.id = s.class_id
LEFT JOIN users u ON u.id = s.class_teacher_id
WHERE c.code = 'DEMO-10' AND c.academic_year = '2025-26'
ORDER BY s.name;

SELECT s.name AS section, sub.subject_name, u.full_name AS subject_teacher
FROM school_section_subject_teachers st
JOIN school_grade_sections s ON s.id = st.section_id
JOIN school_grade_classes c ON c.id = s.class_id
JOIN school_grade_subjects sub ON sub.id = st.subject_id
JOIN users u ON u.id = st.teacher_id
WHERE c.code = 'DEMO-10' AND c.academic_year = '2025-26'
ORDER BY s.name, sub.subject_name;

SELECT s.name AS section, coalesce(st.full_name, u.full_name) AS student, u.email
FROM school_section_enrollments e
JOIN school_grade_sections s ON s.id = e.section_id
JOIN school_grade_classes c ON c.id = s.class_id
JOIN users u ON u.id = e.student_user_id
LEFT JOIN students st ON st.user_id = u.id
WHERE c.code = 'DEMO-10' AND c.academic_year = '2025-26'
ORDER BY s.name, student;
