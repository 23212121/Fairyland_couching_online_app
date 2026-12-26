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
