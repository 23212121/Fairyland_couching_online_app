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
  now(), now() + interval '5 years', true, '935c362a-93bc-46c4-a049-5de3badec42b'::uuid, now()
WHERE NOT EXISTS (
  SELECT 1 FROM courses c WHERE c.id = 'a1000000-0000-4000-8000-000000000010'::uuid
);

INSERT INTO subjects (id, course_id, title, description, sort_order)
SELECT 'a1000000-0000-4000-8000-000000000011'::uuid,
       'a1000000-0000-4000-8000-000000000010'::uuid,
       'Algebra',
       'Chapter-wise algebra lectures, quizzes and practice tests for Class 10.',
       0
WHERE NOT EXISTS (SELECT 1 FROM subjects s WHERE s.id = 'a1000000-0000-4000-8000-000000000011'::uuid);

INSERT INTO subjects (id, course_id, title, description, sort_order)
SELECT 'a2000000-0000-4000-8000-000000000011'::uuid,
       'b23afc09-7265-45b4-b4e0-22009e193bda'::uuid,
       'History notes',
       'Notes, quizzes and tests for the purchased History course.',
       0
WHERE EXISTS (SELECT 1 FROM courses c WHERE c.id = 'b23afc09-7265-45b4-b4e0-22009e193bda'::uuid)
  AND NOT EXISTS (SELECT 1 FROM subjects s WHERE s.course_id = 'b23afc09-7265-45b4-b4e0-22009e193bda'::uuid);

INSERT INTO enrollments (id, course_id, student_id, payment_id, enrolled_at, status)
SELECT gen_random_uuid(), 'a1000000-0000-4000-8000-000000000010'::uuid,
       'c1000000-0000-4000-8000-000000000201'::uuid, gen_random_uuid(), now(), 'ACTIVE'
WHERE NOT EXISTS (
  SELECT 1 FROM enrollments e
  WHERE e.course_id = 'a1000000-0000-4000-8000-000000000010'::uuid
    AND e.student_id = 'c1000000-0000-4000-8000-000000000201'::uuid
);

INSERT INTO course_teachers (id, course_id, teacher_id, subject_id)
SELECT gen_random_uuid(), 'a1000000-0000-4000-8000-000000000010'::uuid,
       'df179526-e9e2-4c1a-a57b-b9c35d0d78c1'::uuid,
       'a1000000-0000-4000-8000-000000000011'::uuid
WHERE NOT EXISTS (
  SELECT 1 FROM course_teachers t
  WHERE t.course_id = 'a1000000-0000-4000-8000-000000000010'::uuid
    AND t.teacher_id = 'df179526-e9e2-4c1a-a57b-b9c35d0d78c1'::uuid
);

INSERT INTO quizzes (id, course_id, subject_id, title, open_at, close_at, time_limit_minutes, created_by, created_at)
SELECT 'b1000000-0000-4000-8000-000000000010'::uuid,
       'a1000000-0000-4000-8000-000000000010'::uuid,
       'a1000000-0000-4000-8000-000000000011'::uuid,
       'Algebra basics', now() - interval '1 day', now() + interval '1 year', 15,
       'df179526-e9e2-4c1a-a57b-b9c35d0d78c1'::uuid, now()
WHERE NOT EXISTS (SELECT 1 FROM quizzes q WHERE q.id = 'b1000000-0000-4000-8000-000000000010'::uuid);

INSERT INTO questions (id, quiz_id, prompt, sort_order) VALUES
('b1000000-0000-4000-8000-000000000011', 'b1000000-0000-4000-8000-000000000010', 'What is the value of x if 2x + 4 = 10?', 0),
('b1000000-0000-4000-8000-000000000012', 'b1000000-0000-4000-8000-000000000010', 'Which of these is a linear equation?', 1),
('b1000000-0000-4000-8000-000000000013', 'b1000000-0000-4000-8000-000000000010', 'The square of 12 is:', 2)
ON CONFLICT DO NOTHING;

INSERT INTO answer_options (id, question_id, text, correct, sort_order) VALUES
('b1000000-0000-4000-8000-000000000021', 'b1000000-0000-4000-8000-000000000011', '2', false, 0),
('b1000000-0000-4000-8000-000000000022', 'b1000000-0000-4000-8000-000000000011', '3', true, 1),
('b1000000-0000-4000-8000-000000000023', 'b1000000-0000-4000-8000-000000000011', '6', false, 2),
('b1000000-0000-4000-8000-000000000024', 'b1000000-0000-4000-8000-000000000011', '8', false, 3),
('b1000000-0000-4000-8000-000000000025', 'b1000000-0000-4000-8000-000000000012', 'x^2 + 1 = 0', false, 0),
('b1000000-0000-4000-8000-000000000026', 'b1000000-0000-4000-8000-000000000012', '2x + 3 = 7', true, 1),
('b1000000-0000-4000-8000-000000000027', 'b1000000-0000-4000-8000-000000000012', 'x^3 = 8', false, 2),
('b1000000-0000-4000-8000-000000000028', 'b1000000-0000-4000-8000-000000000012', '1/x = 4', false, 3),
('b1000000-0000-4000-8000-000000000029', 'b1000000-0000-4000-8000-000000000013', '24', false, 0),
('b1000000-0000-4000-8000-000000000030', 'b1000000-0000-4000-8000-000000000013', '112', false, 1),
('b1000000-0000-4000-8000-000000000031', 'b1000000-0000-4000-8000-000000000013', '144', true, 2),
('b1000000-0000-4000-8000-000000000032', 'b1000000-0000-4000-8000-000000000013', '164', false, 3)
ON CONFLICT DO NOTHING;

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
  'df179526-e9e2-4c1a-a57b-b9c35d0d78c1'::uuid,
  3, 15, 6, 40, 20, false, 0, 3, false, false, true,
  now() - interval '1 day', now() + interval '1 year', 'PUBLISHED',
  'df179526-e9e2-4c1a-a57b-b9c35d0d78c1'::uuid, now(), now()
WHERE NOT EXISTS (SELECT 1 FROM tests t WHERE t.id = 'b1000000-0000-4000-8000-000000000040'::uuid);

INSERT INTO test_questions (id, test_id, question_text, answer_type, marks, question_order, evaluation_mode) VALUES
('b1000000-0000-4000-8000-000000000041', 'b1000000-0000-4000-8000-000000000040', 'Solve: 5x = 20. What is x?', 'RADIO', 5, 0, 'AUTO'),
('b1000000-0000-4000-8000-000000000042', 'b1000000-0000-4000-8000-000000000040', 'The coefficient of x in 7x - 3 is:', 'RADIO', 5, 1, 'AUTO'),
('b1000000-0000-4000-8000-000000000043', 'b1000000-0000-4000-8000-000000000040', 'True or false: every linear equation has exactly one solution.', 'RADIO', 5, 2, 'AUTO')
ON CONFLICT DO NOTHING;

INSERT INTO question_options (id, question_id, option_value, is_correct, option_order) VALUES
('b1000000-0000-4000-8000-000000000051', 'b1000000-0000-4000-8000-000000000041', '2', false, 0),
('b1000000-0000-4000-8000-000000000052', 'b1000000-0000-4000-8000-000000000041', '4', true, 1),
('b1000000-0000-4000-8000-000000000053', 'b1000000-0000-4000-8000-000000000041', '5', false, 2),
('b1000000-0000-4000-8000-000000000054', 'b1000000-0000-4000-8000-000000000041', '15', false, 3),
('b1000000-0000-4000-8000-000000000055', 'b1000000-0000-4000-8000-000000000042', '3', false, 0),
('b1000000-0000-4000-8000-000000000056', 'b1000000-0000-4000-8000-000000000042', '-3', false, 1),
('b1000000-0000-4000-8000-000000000057', 'b1000000-0000-4000-8000-000000000042', '7', true, 2),
('b1000000-0000-4000-8000-000000000058', 'b1000000-0000-4000-8000-000000000042', 'x', false, 3),
('b1000000-0000-4000-8000-000000000059', 'b1000000-0000-4000-8000-000000000043', 'True', true, 0),
('b1000000-0000-4000-8000-000000000060', 'b1000000-0000-4000-8000-000000000043', 'False', false, 1),
('b1000000-0000-4000-8000-000000000061', 'b1000000-0000-4000-8000-000000000043', 'Only when x is positive', false, 2),
('b1000000-0000-4000-8000-000000000062', 'b1000000-0000-4000-8000-000000000043', 'Cannot say', false, 3)
ON CONFLICT DO NOTHING;

UPDATE enrollments SET status = 'ACTIVE'
WHERE student_id = 'c1000000-0000-4000-8000-000000000201'::uuid AND (status IS NULL OR status = '');
