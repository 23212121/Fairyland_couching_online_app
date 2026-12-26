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
