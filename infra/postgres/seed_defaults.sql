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
