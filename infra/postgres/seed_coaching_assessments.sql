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
