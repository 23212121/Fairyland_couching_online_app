-- =============================================================================
-- Fairyland PostgreSQL schema (single file)
-- =============================================================================
-- Database: fairylandb
-- Snapshot of the live schema: every table, column, key, index, sequence, and function.
-- Tables: 105
--
-- Read this file for the full schema. Each CREATE TABLE lists all columns.
--
-- Apply on an empty database (connect to fairylandb first):
--   Get-Content infra\postgres\fairyland_all_schema.sql | docker exec -i fairyland-postgres-1 psql -U fairyland -d fairylandb
-- =============================================================================

-- Table list
--   admission_sms
--   announcements
--   answer_options
--   app_menus
--   assignment_settings
--   attempts
--   catalog_subjects
--   chat_messages
--   class_assignment_requests
--   class_periods
--   class_schedule_history
--   coaching_assignment_attachments
--   coaching_assignment_submissions
--   coaching_assignments
--   content_folders
--   content_library
--   course_chapters
--   course_lessons
--   course_pricing_plans
--   course_teachers
--   courses
--   download_logs
--   enrollment_audit
--   enrollments
--   hrm_announcements
--   hrm_attendance
--   hrm_attendance_corrections
--   hrm_holidays
--   hrm_leave_audit
--   hrm_leave_balance_tx
--   hrm_leave_days
--   hrm_leave_policies
--   hrm_leave_requests
--   hrm_objectives
--   hrm_posts
--   hrm_reviews
--   hrm_school_site
--   hrm_wfh_requests
--   hrm_wifi_challenge
--   learning_assignment_students
--   learning_assignment_teachers
--   learning_assignments
--   learning_plan_items
--   learning_plans
--   lesson_progress
--   live_class_attendance
--   live_class_messages
--   live_class_students
--   live_classes
--   login_otps
--   materials
--   menu_file_logs
--   menu_files
--   menu_rights
--   notifications
--   payment_verifications
--   payments
--   question_options
--   questions
--   quizzes
--   recordings
--   refresh_tokens
--   schema_columns
--   school_calendar_events
--   school_extra_class_attendance
--   school_extra_class_students
--   school_extra_classes
--   school_grade_classes
--   school_grade_sections
--   school_grade_subject_chapters
--   school_grade_subjects
--   school_homework
--   school_homework_submissions
--   school_section_enrollments
--   school_section_subject_teachers
--   school_section_teachers
--   school_student_leave
--   school_student_notices
--   school_student_subjects
--   school_subject_master
--   staff_attendance
--   staff_performance
--   staff_salary
--   stored_files
--   student_academic_history
--   student_academic_records
--   student_admissions
--   student_answers
--   student_classes
--   student_content_progress
--   student_enrollments
--   student_fee_accounts
--   student_fees
--   student_guardians
--   student_tests
--   students
--   subjects
--   support_messages
--   teacher_onboarding
--   teacher_subjects
--   test_questions
--   tests
--   users
--   video_upload_parts
--   video_upload_sessions

-- ========== Sequences ==========

CREATE SEQUENCE IF NOT EXISTS admission_code_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;
CREATE SEQUENCE IF NOT EXISTS school_grade_subject_public_id_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;
CREATE SEQUENCE IF NOT EXISTS student_code_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;
CREATE SEQUENCE IF NOT EXISTS teacher_code_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;
CREATE SEQUENCE IF NOT EXISTS user_public_id_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;

-- ========== Functions ==========

CREATE OR REPLACE FUNCTION refresh_schema_columns()
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO schema_columns (
    table_name,
    column_name,
    data_type,
    character_maximum_length,
    numeric_precision,
    numeric_scale,
    is_nullable,
    column_default,
    ordinal_position
  )
  SELECT
    c.table_name,
    c.column_name,
    c.data_type,
    c.character_maximum_length,
    c.numeric_precision,
    c.numeric_scale,
    c.is_nullable = 'YES',
    c.column_default,
    c.ordinal_position
  FROM information_schema.columns c
  WHERE c.table_schema = 'public'
  ON CONFLICT (table_name, column_name) DO UPDATE SET
    data_type = EXCLUDED.data_type,
    character_maximum_length = EXCLUDED.character_maximum_length,
    numeric_precision = EXCLUDED.numeric_precision,
    numeric_scale = EXCLUDED.numeric_scale,
    is_nullable = EXCLUDED.is_nullable,
    column_default = EXCLUDED.column_default,
    ordinal_position = EXCLUDED.ordinal_position,
    recorded_at = now();

  DELETE FROM schema_columns existing
  WHERE NOT EXISTS (
    SELECT 1
    FROM information_schema.columns c
    WHERE c.table_schema = 'public'
      AND c.table_name = existing.table_name
      AND c.column_name = existing.column_name
  );
END;
$$;

CREATE OR REPLACE FUNCTION schema_columns_on_ddl()
RETURNS event_trigger
LANGUAGE plpgsql
AS $$
BEGIN
  PERFORM refresh_schema_columns();
END;
$$;

-- ========== Tables ==========

-- ----- admission_sms -----
CREATE TABLE IF NOT EXISTS admission_sms (
  id uuid NOT NULL,
  student_id uuid NOT NULL,
  from_number character varying(20) NOT NULL,
  to_number character varying(20) NOT NULL,
  body character varying(500) NOT NULL,
  status character varying(20) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT admission_sms_pkey PRIMARY KEY (id)
);

-- ----- announcements -----
CREATE TABLE IF NOT EXISTS announcements (
  id uuid NOT NULL,
  audience character varying(255) NOT NULL,
  body character varying(4000) NOT NULL,
  course_id uuid,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  created_by_name character varying(255) NOT NULL,
  subject_id uuid,
  title character varying(255) NOT NULL,
  CONSTRAINT announcements_pkey PRIMARY KEY (id),
  CONSTRAINT announcements_audience_check CHECK (audience::text = ANY (ARRAY['ALL'::character varying::text, 'COURSE'::character varying::text, 'SUBJECT'::character varying::text]))
);

-- ----- answer_options -----
CREATE TABLE IF NOT EXISTS answer_options (
  id uuid NOT NULL,
  correct boolean NOT NULL,
  sort_order integer NOT NULL,
  text character varying(1000) NOT NULL,
  question_id uuid NOT NULL,
  CONSTRAINT answer_options_pkey PRIMARY KEY (id)
);

-- ----- app_menus -----
CREATE TABLE IF NOT EXISTS app_menus (
  id uuid NOT NULL,
  parent_id uuid,
  name character varying(80) NOT NULL,
  description character varying(1000),
  show_description boolean NOT NULL,
  image_bucket character varying(120),
  image_object_key character varying(700),
  image_s3_location character varying(1000),
  image_content_type character varying(255),
  image_stored_file_id uuid,
  sort_order integer NOT NULL,
  depth integer NOT NULL,
  path_label character varying(1000) NOT NULL,
  s3_prefix character varying(1000) NOT NULL,
  bucket character varying(120) NOT NULL,
  s3_location character varying(1000) NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  class_name character varying(40),
  route_path character varying(500),
  CONSTRAINT app_menus_pkey PRIMARY KEY (id),
  CONSTRAINT app_menus_depth_check CHECK (depth >= 0 AND depth < 8)
);

-- ----- assignment_settings -----
CREATE TABLE IF NOT EXISTS assignment_settings (
  id uuid NOT NULL,
  allow_self_assign boolean DEFAULT true NOT NULL,
  require_admin_approval boolean DEFAULT true NOT NULL,
  max_classes_per_teacher integer DEFAULT 8 NOT NULL,
  max_hours_per_day integer DEFAULT 6 NOT NULL,
  CONSTRAINT assignment_settings_pkey PRIMARY KEY (id)
);

-- ----- attempts -----
CREATE TABLE IF NOT EXISTS attempts (
  id uuid NOT NULL,
  expires_at timestamp(6) with time zone NOT NULL,
  quiz_id uuid NOT NULL,
  score integer NOT NULL,
  started_at timestamp(6) with time zone NOT NULL,
  student_id uuid NOT NULL,
  student_name character varying(255) NOT NULL,
  submitted_at timestamp(6) with time zone,
  total integer NOT NULL,
  CONSTRAINT attempts_pkey PRIMARY KEY (id),
  CONSTRAINT ukqpkp9i5auqswkdnw2o7vy3fx8 UNIQUE (quiz_id, student_id)
);

-- ----- catalog_subjects -----
CREATE TABLE IF NOT EXISTS catalog_subjects (
  id uuid NOT NULL,
  code character varying(32),
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  description character varying(2000),
  published boolean NOT NULL,
  sort_order integer NOT NULL,
  title character varying(120) NOT NULL,
  CONSTRAINT catalog_subjects_pkey PRIMARY KEY (id)
);

-- ----- chat_messages -----
CREATE TABLE IF NOT EXISTS chat_messages (
  id uuid NOT NULL,
  body character varying(2000) NOT NULL,
  course_id uuid NOT NULL,
  sender_id uuid NOT NULL,
  sender_name character varying(255) NOT NULL,
  sent_at timestamp(6) with time zone NOT NULL,
  CONSTRAINT chat_messages_pkey PRIMARY KEY (id)
);

-- ----- class_assignment_requests -----
CREATE TABLE IF NOT EXISTS class_assignment_requests (
  id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  class_name character varying(120) NOT NULL,
  section_name character varying(32),
  subject_name character varying(120) NOT NULL,
  start_time character varying(5) NOT NULL,
  end_time character varying(5) NOT NULL,
  days character varying(64),
  room character varying(64),
  status character varying(16) NOT NULL,
  requested_at timestamp with time zone NOT NULL,
  reviewed_at timestamp with time zone,
  reviewer_id uuid,
  note character varying(500),
  subject_id uuid,
  CONSTRAINT class_assignment_requests_pkey PRIMARY KEY (id)
);

-- ----- class_periods -----
CREATE TABLE IF NOT EXISTS class_periods (
  id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  subject_name character varying(120) NOT NULL,
  class_name character varying(120) NOT NULL,
  start_time character varying(5) NOT NULL,
  end_time character varying(5) NOT NULL,
  section_name character varying(64),
  days character varying(64),
  room character varying(64),
  status character varying(16),
  subject_id uuid,
  CONSTRAINT class_periods_pkey PRIMARY KEY (id)
);

-- ----- class_schedule_history -----
CREATE TABLE IF NOT EXISTS class_schedule_history (
  id uuid NOT NULL,
  period_id uuid,
  teacher_id uuid,
  action character varying(24) NOT NULL,
  class_name character varying(120),
  subject_name character varying(120),
  previous_start character varying(5),
  previous_end character varying(5),
  previous_days character varying(64),
  new_start character varying(5),
  new_end character varying(5),
  new_days character varying(64),
  changed_by uuid,
  changed_at timestamp with time zone NOT NULL,
  note character varying(500),
  subject_id uuid,
  CONSTRAINT class_schedule_history_pkey PRIMARY KEY (id)
);

-- ----- coaching_assignment_attachments -----
CREATE TABLE IF NOT EXISTS coaching_assignment_attachments (
  id uuid NOT NULL,
  assignment_id uuid NOT NULL,
  bucket character varying(128),
  content_type character varying(128),
  created_at timestamp(6) with time zone NOT NULL,
  file_name character varying(255) NOT NULL,
  kind character varying(16) NOT NULL,
  object_key character varying(512) NOT NULL,
  s3location character varying(512),
  size_bytes bigint NOT NULL,
  submission_id uuid,
  uploaded_by uuid,
  CONSTRAINT coaching_assignment_attachments_pkey PRIMARY KEY (id)
);

-- ----- coaching_assignment_submissions -----
CREATE TABLE IF NOT EXISTS coaching_assignment_submissions (
  id uuid NOT NULL,
  answer_text character varying(8000),
  assignment_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  feedback character varying(2000),
  graded_at timestamp(6) with time zone,
  marks integer,
  status character varying(16) NOT NULL,
  student_user_id uuid NOT NULL,
  submitted_at timestamp(6) with time zone,
  viewed_at timestamp(6) with time zone,
  CONSTRAINT coaching_assignment_submissions_pkey PRIMARY KEY (id),
  CONSTRAINT ukk1kqo9rc9lgcb3ejmg9q84bto UNIQUE (assignment_id, student_user_id)
);

-- ----- coaching_assignments -----
CREATE TABLE IF NOT EXISTS coaching_assignments (
  id uuid NOT NULL,
  class_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  due_at timestamp(6) with time zone,
  instructions character varying(4000),
  max_marks integer NOT NULL,
  pass_marks integer NOT NULL,
  section_id uuid,
  status character varying(16) NOT NULL,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  title character varying(200) NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  CONSTRAINT coaching_assignments_pkey PRIMARY KEY (id)
);

-- ----- content_folders -----
CREATE TABLE IF NOT EXISTS content_folders (
  id uuid NOT NULL,
  bucket character varying(120) NOT NULL,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  name character varying(80) NOT NULL,
  parent_id uuid,
  s3_location character varying(1000) NOT NULL,
  s3prefix character varying(1000) NOT NULL,
  subject_id uuid NOT NULL,
  CONSTRAINT content_folders_pkey PRIMARY KEY (id)
);

-- ----- content_library -----
CREATE TABLE IF NOT EXISTS content_library (
  id uuid NOT NULL,
  approved_at timestamp(6) with time zone,
  approved_by uuid,
  bucket character varying(120) NOT NULL,
  catalog_subject_id uuid,
  content_mime character varying(255) NOT NULL,
  content_type character varying(24) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  description character varying(4000),
  duration_seconds integer,
  file_name character varying(255) NOT NULL,
  object_key character varying(700) NOT NULL,
  s3location character varying(1000) NOT NULL,
  size_bytes bigint NOT NULL,
  status character varying(24) NOT NULL,
  title character varying(255) NOT NULL,
  topic_label character varying(200),
  updated_at timestamp(6) with time zone NOT NULL,
  uploaded_by uuid NOT NULL,
  CONSTRAINT content_library_pkey PRIMARY KEY (id)
);

-- ----- course_chapters -----
CREATE TABLE IF NOT EXISTS course_chapters (
  id uuid NOT NULL,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  description character varying(2000),
  sort_order integer NOT NULL,
  title character varying(255) NOT NULL,
  CONSTRAINT course_chapters_pkey PRIMARY KEY (id)
);

-- ----- course_lessons -----
CREATE TABLE IF NOT EXISTS course_lessons (
  id uuid NOT NULL,
  chapter_id uuid,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  description character varying(4000),
  duration_seconds integer,
  external_url character varying(1000),
  object_key character varying(700),
  preview boolean NOT NULL,
  publish_at timestamp(6) with time zone,
  sequence_no integer NOT NULL,
  source_type character varying(24) NOT NULL,
  status character varying(24) NOT NULL,
  thumbnail_url character varying(1000),
  title character varying(255) NOT NULL,
  content_library_id uuid,
  CONSTRAINT course_lessons_pkey PRIMARY KEY (id)
);

-- ----- course_pricing_plans -----
CREATE TABLE IF NOT EXISTS course_pricing_plans (
  id uuid NOT NULL,
  amount_inr numeric(12,2) NOT NULL,
  course_id uuid NOT NULL,
  name character varying(80) NOT NULL,
  recommended boolean NOT NULL,
  validity_days integer NOT NULL,
  CONSTRAINT course_pricing_plans_pkey PRIMARY KEY (id)
);

-- ----- course_teachers -----
CREATE TABLE IF NOT EXISTS course_teachers (
  id uuid NOT NULL,
  course_id uuid NOT NULL,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  CONSTRAINT course_teachers_pkey PRIMARY KEY (id)
);

-- ----- courses -----
CREATE TABLE IF NOT EXISTS courses (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  description character varying(4000),
  end_at timestamp(6) with time zone NOT NULL,
  price_inr numeric(12,2) NOT NULL,
  published boolean NOT NULL,
  start_at timestamp(6) with time zone NOT NULL,
  title character varying(255) NOT NULL,
  class_name character varying(120),
  discount_enabled boolean DEFAULT false NOT NULL,
  free boolean DEFAULT false NOT NULL,
  lifetime boolean DEFAULT false NOT NULL,
  list_price_inr numeric(12,2),
  section_name character varying(32),
  subject_code character varying(64),
  validity_days integer,
  validity_months integer,
  assignments_included boolean DEFAULT true NOT NULL,
  banner_url character varying(1000),
  duration_label character varying(64),
  language character varying(64),
  lecture_count integer,
  live_classes_per_week integer,
  objectives character varying(4000),
  study_materials_included boolean DEFAULT true NOT NULL,
  teacher_display_name character varying(120),
  approval_status character varying(24),
  catalog_subject_id uuid,
  catalog_section_id uuid,
  CONSTRAINT courses_pkey PRIMARY KEY (id)
);

-- ----- download_logs -----
CREATE TABLE IF NOT EXISTS download_logs (
  id uuid NOT NULL,
  downloaded_at timestamp(6) with time zone NOT NULL,
  recording_id uuid NOT NULL,
  title character varying(255) NOT NULL,
  user_id uuid NOT NULL,
  CONSTRAINT download_logs_pkey PRIMARY KEY (id)
);

-- ----- enrollment_audit -----
CREATE TABLE IF NOT EXISTS enrollment_audit (
  id uuid NOT NULL,
  action character varying(40) NOT NULL,
  actor_id uuid,
  created_at timestamp(6) with time zone NOT NULL,
  enrollment_id uuid NOT NULL,
  remarks character varying(1000),
  CONSTRAINT enrollment_audit_pkey PRIMARY KEY (id)
);

-- ----- enrollments -----
CREATE TABLE IF NOT EXISTS enrollments (
  id uuid NOT NULL,
  course_id uuid NOT NULL,
  enrolled_at timestamp(6) with time zone NOT NULL,
  payment_id uuid NOT NULL,
  student_id uuid NOT NULL,
  expires_at timestamp(6) with time zone,
  plan_id uuid,
  status character varying(32),
  activated_at timestamp(6) with time zone,
  last_expiry_notice_days integer,
  CONSTRAINT enrollments_pkey PRIMARY KEY (id),
  CONSTRAINT uki0g6mfijtuh199nj653nva6j5 UNIQUE (course_id, student_id),
  CONSTRAINT ukm18ecltpatqfv3g52g1e77a8u UNIQUE (payment_id)
);

-- ----- hrm_announcements -----
CREATE TABLE IF NOT EXISTS hrm_announcements (
  id uuid NOT NULL,
  title character varying(160) NOT NULL,
  body character varying(1000) NOT NULL,
  author_name character varying(160) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT hrm_announcements_pkey PRIMARY KEY (id)
);

-- ----- hrm_attendance -----
CREATE TABLE IF NOT EXISTS hrm_attendance (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  day date NOT NULL,
  in_time time without time zone,
  out_time time without time zone,
  status character varying(20) NOT NULL,
  check_in_latitude double precision,
  check_in_longitude double precision,
  location_verified boolean,
  reported_wifi_ssid character varying(255),
  server_distance_meters integer,
  verification_note character varying(255),
  wifi_verified boolean,
  check_out_distance_meters integer,
  check_out_latitude double precision,
  check_out_location_verified boolean,
  check_out_longitude double precision,
  CONSTRAINT hrm_attendance_pkey PRIMARY KEY (id),
  CONSTRAINT hrm_attendance_person_day_uk UNIQUE (person_id, day),
  CONSTRAINT ukc3kvt85jwljg4knornkvq9po UNIQUE (person_id, day)
);

-- ----- hrm_attendance_corrections -----
CREATE TABLE IF NOT EXISTS hrm_attendance_corrections (
  id uuid NOT NULL,
  admin_remarks character varying(500),
  created_at timestamp(6) with time zone NOT NULL,
  day date NOT NULL,
  person_id uuid NOT NULL,
  person_name character varying(160) NOT NULL,
  reason character varying(500),
  requested_in time(6) without time zone,
  requested_out time(6) without time zone,
  status character varying(20) NOT NULL,
  CONSTRAINT hrm_attendance_corrections_pkey PRIMARY KEY (id)
);

-- ----- hrm_holidays -----
CREATE TABLE IF NOT EXISTS hrm_holidays (
  id uuid NOT NULL,
  holiday_date date NOT NULL,
  reason character varying(200) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT hrm_holidays_pkey PRIMARY KEY (id)
);

-- ----- hrm_leave_audit -----
CREATE TABLE IF NOT EXISTS hrm_leave_audit (
  id uuid NOT NULL,
  action character varying(40) NOT NULL,
  actor_id uuid NOT NULL,
  actor_name character varying(160) NOT NULL,
  actor_role character varying(40) NOT NULL,
  admin_override boolean NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  new_from_date date,
  new_status character varying(20),
  new_to_date date,
  notified_employee boolean NOT NULL,
  notified_manager boolean NOT NULL,
  previous_from_date date,
  previous_status character varying(20),
  previous_to_date date,
  reason character varying(800),
  request_id uuid NOT NULL,
  CONSTRAINT hrm_leave_audit_pkey PRIMARY KEY (id)
);

-- ----- hrm_leave_balance_tx -----
CREATE TABLE IF NOT EXISTS hrm_leave_balance_tx (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  delta_days integer NOT NULL,
  leave_type character varying(40) NOT NULL,
  person_id uuid NOT NULL,
  reason character varying(200),
  request_id uuid,
  year integer NOT NULL,
  CONSTRAINT hrm_leave_balance_tx_pkey PRIMARY KEY (id)
);

-- ----- hrm_leave_days -----
CREATE TABLE IF NOT EXISTS hrm_leave_days (
  id uuid NOT NULL,
  day date NOT NULL,
  day_status character varying(20) NOT NULL,
  person_id uuid NOT NULL,
  request_id uuid NOT NULL,
  CONSTRAINT hrm_leave_days_pkey PRIMARY KEY (id),
  CONSTRAINT uknoia2y0vhudh7tvpr6c0i8kyp UNIQUE (request_id, day)
);

-- ----- hrm_leave_policies -----
CREATE TABLE IF NOT EXISTS hrm_leave_policies (
  id uuid NOT NULL,
  name character varying(40) NOT NULL,
  days integer NOT NULL,
  sort_order integer NOT NULL,
  CONSTRAINT hrm_leave_policies_pkey PRIMARY KEY (id),
  CONSTRAINT hrm_leave_policies_name_key UNIQUE (name)
);

-- ----- hrm_leave_requests -----
CREATE TABLE IF NOT EXISTS hrm_leave_requests (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  person_name character varying(160) NOT NULL,
  leave_type character varying(40) NOT NULL,
  from_date date NOT NULL,
  to_date date NOT NULL,
  reason character varying(500),
  status character varying(20) NOT NULL,
  approver_remarks character varying(500),
  created_at timestamp with time zone NOT NULL,
  admin_override boolean DEFAULT false NOT NULL,
  approved_from_date date,
  approved_to_date date,
  department character varying(80),
  last_actor_id uuid,
  last_actor_name character varying(160),
  manager_acted_at timestamp(6) with time zone,
  manager_id uuid,
  manager_name character varying(160),
  manager_remarks character varying(500),
  manager_status character varying(20),
  original_from_date date,
  original_to_date date,
  public_code character varying(20),
  updated_at timestamp(6) with time zone,
  contact_details character varying(80),
  duration character varying(20),
  handover_notes character varying(500),
  CONSTRAINT hrm_leave_requests_pkey PRIMARY KEY (id)
);

-- ----- hrm_objectives -----
CREATE TABLE IF NOT EXISTS hrm_objectives (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  due_date date NOT NULL,
  initiatives character varying(4000),
  key_results character varying(4000),
  objective_type character varying(40) NOT NULL,
  owner_name character varying(120) NOT NULL,
  person_id uuid NOT NULL,
  progress_percent integer NOT NULL,
  status character varying(40) NOT NULL,
  tags character varying(300),
  target_percent integer NOT NULL,
  timeframe character varying(20) NOT NULL,
  title character varying(500) NOT NULL,
  visibility character varying(20) NOT NULL,
  weight_percent integer NOT NULL,
  CONSTRAINT hrm_objectives_pkey PRIMARY KEY (id)
);

-- ----- hrm_posts -----
CREATE TABLE IF NOT EXISTS hrm_posts (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  author_name character varying(160) NOT NULL,
  body character varying(1000) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT hrm_posts_pkey PRIMARY KEY (id)
);

-- ----- hrm_reviews -----
CREATE TABLE IF NOT EXISTS hrm_reviews (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  review_date date NOT NULL,
  rating integer NOT NULL,
  strengths character varying(500),
  improvements character varying(500),
  manager_remarks character varying(500),
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT hrm_reviews_pkey PRIMARY KEY (id),
  CONSTRAINT hrm_reviews_rating_check CHECK (rating >= 1 AND rating <= 5)
);

-- ----- hrm_school_site -----
CREATE TABLE IF NOT EXISTS hrm_school_site (
  id uuid NOT NULL,
  latitude double precision NOT NULL,
  longitude double precision NOT NULL,
  radius_meters integer NOT NULL,
  school_name character varying(160) NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  updated_by character varying(160),
  CONSTRAINT hrm_school_site_pkey PRIMARY KEY (id)
);

-- ----- hrm_wfh_requests -----
CREATE TABLE IF NOT EXISTS hrm_wfh_requests (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  person_name character varying(160) NOT NULL,
  from_date date NOT NULL,
  to_date date NOT NULL,
  note character varying(500),
  notify_to character varying(160),
  status character varying(20) NOT NULL,
  approver_remarks character varying(500),
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT hrm_wfh_requests_pkey PRIMARY KEY (id)
);

-- ----- hrm_wifi_challenge -----
CREATE TABLE IF NOT EXISTS hrm_wifi_challenge (
  id uuid NOT NULL,
  consumed boolean NOT NULL,
  expires_at timestamp(6) with time zone NOT NULL,
  person_id uuid NOT NULL,
  reported_ssid character varying(255),
  token character varying(64) NOT NULL,
  CONSTRAINT hrm_wifi_challenge_pkey PRIMARY KEY (id),
  CONSTRAINT ukpfav7w6horagnhv2igfqn070f UNIQUE (token)
);

-- ----- learning_assignment_students -----
CREATE TABLE IF NOT EXISTS learning_assignment_students (
  id uuid NOT NULL,
  assignment_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  CONSTRAINT learning_assignment_students_pkey PRIMARY KEY (id)
);

-- ----- learning_assignment_teachers -----
CREATE TABLE IF NOT EXISTS learning_assignment_teachers (
  id uuid NOT NULL,
  assignment_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  CONSTRAINT learning_assignment_teachers_pkey PRIMARY KEY (id)
);

-- ----- learning_assignments -----
CREATE TABLE IF NOT EXISTS learning_assignments (
  id uuid NOT NULL,
  course_id uuid,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  end_at timestamp(6) with time zone,
  plan_id uuid NOT NULL,
  published_at timestamp(6) with time zone,
  section_id uuid,
  start_at timestamp(6) with time zone,
  status character varying(24) NOT NULL,
  title character varying(255) NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  CONSTRAINT learning_assignments_pkey PRIMARY KEY (id)
);

-- ----- learning_plan_items -----
CREATE TABLE IF NOT EXISTS learning_plan_items (
  id uuid NOT NULL,
  available_from timestamp(6) with time zone,
  available_until timestamp(6) with time zone,
  content_library_id uuid,
  course_lesson_id uuid,
  item_type character varying(24) NOT NULL,
  mandatory boolean NOT NULL,
  plan_id uuid NOT NULL,
  sequence_no integer NOT NULL,
  title character varying(255) NOT NULL,
  CONSTRAINT learning_plan_items_pkey PRIMARY KEY (id)
);

-- ----- learning_plans -----
CREATE TABLE IF NOT EXISTS learning_plans (
  id uuid NOT NULL,
  catalog_course_id uuid,
  catalog_subject_id uuid,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  description character varying(4000),
  status character varying(24) NOT NULL,
  title character varying(255) NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  CONSTRAINT learning_plans_pkey PRIMARY KEY (id)
);

-- ----- lesson_progress -----
CREATE TABLE IF NOT EXISTS lesson_progress (
  id uuid NOT NULL,
  completed boolean NOT NULL,
  course_id uuid NOT NULL,
  lesson_id uuid NOT NULL,
  position_seconds integer NOT NULL,
  student_id uuid NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  CONSTRAINT lesson_progress_pkey PRIMARY KEY (id),
  CONSTRAINT uke61llilib3ygeij2bcjle9w1l UNIQUE (lesson_id, student_id)
);

-- ----- live_class_attendance -----
CREATE TABLE IF NOT EXISTS live_class_attendance (
  id uuid NOT NULL,
  duration_seconds bigint NOT NULL,
  joined_at timestamp(6) with time zone NOT NULL,
  left_at timestamp(6) with time zone,
  live_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  CONSTRAINT live_class_attendance_pkey PRIMARY KEY (id)
);

-- ----- live_class_messages -----
CREATE TABLE IF NOT EXISTS live_class_messages (
  id uuid NOT NULL,
  answered boolean NOT NULL,
  body character varying(2000) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  live_class_id uuid NOT NULL,
  message_status character varying(24) NOT NULL,
  parent_message_id uuid,
  sender_type character varying(16) NOT NULL,
  student_name character varying(120),
  student_user_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  CONSTRAINT live_class_messages_pkey PRIMARY KEY (id)
);

-- ----- live_class_students -----
CREATE TABLE IF NOT EXISTS live_class_students (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  live_class_id uuid NOT NULL,
  status character varying(24) NOT NULL,
  student_user_id uuid NOT NULL,
  CONSTRAINT live_class_students_pkey PRIMARY KEY (id)
);

-- ----- live_classes -----
CREATE TABLE IF NOT EXISTS live_classes (
  id uuid NOT NULL,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  end_at timestamp(6) with time zone NOT NULL,
  reminder_sent boolean NOT NULL,
  start_at timestamp(6) with time zone NOT NULL,
  subject_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  title character varying(255) NOT NULL,
  access_type character varying(24),
  chat_enabled boolean,
  class_name character varying(120),
  description character varying(2000),
  ended_at timestamp(6) with time zone,
  recording_enabled boolean,
  section_name character varying(64),
  started_at timestamp(6) with time zone,
  status character varying(24),
  student_selection character varying(24),
  topic character varying(255),
  CONSTRAINT live_classes_pkey PRIMARY KEY (id)
);

-- ----- login_otps -----
CREATE TABLE IF NOT EXISTS login_otps (
  id uuid NOT NULL,
  channel character varying(16) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  destination character varying(255) NOT NULL,
  expires_at timestamp(6) with time zone NOT NULL,
  otp_hash character varying(64) NOT NULL,
  verified boolean NOT NULL,
  verified_at timestamp(6) with time zone,
  CONSTRAINT login_otps_pkey PRIMARY KEY (id)
);

-- ----- materials -----
CREATE TABLE IF NOT EXISTS materials (
  id uuid NOT NULL,
  content_type character varying(255) NOT NULL,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  file_name character varying(255) NOT NULL,
  object_key character varying(700) NOT NULL,
  size_bytes bigint NOT NULL,
  subject_id uuid NOT NULL,
  title character varying(255) NOT NULL,
  uploaded_by uuid NOT NULL,
  bucket character varying(120) NOT NULL,
  s3_location character varying(1000) NOT NULL,
  stored_file_id uuid NOT NULL,
  folder_id uuid,
  cover_bucket character varying(120),
  cover_content_type character varying(255),
  cover_object_key character varying(700),
  cover_s3_location character varying(1000),
  cover_stored_file_id uuid,
  description character varying(1000),
  CONSTRAINT materials_pkey PRIMARY KEY (id)
);

-- ----- menu_file_logs -----
CREATE TABLE IF NOT EXISTS menu_file_logs (
  id uuid NOT NULL,
  menu_file_id uuid NOT NULL,
  menu_id uuid NOT NULL,
  menu_path character varying(1000) NOT NULL,
  file_title character varying(255) NOT NULL,
  user_id uuid NOT NULL,
  user_name character varying(255) NOT NULL,
  action character varying(40) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT menu_file_logs_pkey PRIMARY KEY (id)
);

-- ----- menu_files -----
CREATE TABLE IF NOT EXISTS menu_files (
  id uuid NOT NULL,
  menu_id uuid NOT NULL,
  menu_path character varying(1000) NOT NULL,
  title character varying(255) NOT NULL,
  file_name character varying(255) NOT NULL,
  object_key character varying(700) NOT NULL,
  bucket character varying(120) NOT NULL,
  s3_location character varying(1000) NOT NULL,
  stored_file_id uuid NOT NULL,
  content_type character varying(255) NOT NULL,
  size_bytes bigint NOT NULL,
  kind character varying(40) NOT NULL,
  uploaded_by uuid NOT NULL,
  created_at timestamp with time zone NOT NULL,
  description character varying(1000),
  image_bucket character varying(120),
  image_object_key character varying(700),
  image_s3_location character varying(1000),
  image_content_type character varying(255),
  CONSTRAINT menu_files_pkey PRIMARY KEY (id),
  CONSTRAINT menu_files_kind_check CHECK (kind::text = ANY (ARRAY['VIDEO'::character varying, 'PDF'::character varying, 'FILE'::character varying]::text[]))
);

-- ----- menu_rights -----
CREATE TABLE IF NOT EXISTS menu_rights (
  id uuid NOT NULL,
  menu_key character varying(80) NOT NULL,
  menu_name character varying(120) NOT NULL,
  assigned integer DEFAULT 1 NOT NULL,
  sort_order integer DEFAULT 0 NOT NULL,
  CONSTRAINT menu_rights_pkey PRIMARY KEY (id),
  CONSTRAINT menu_rights_menu_key_key UNIQUE (menu_key),
  CONSTRAINT menu_rights_assigned_check CHECK (assigned = ANY (ARRAY[0, 1]))
);

-- ----- notifications -----
CREATE TABLE IF NOT EXISTS notifications (
  id uuid NOT NULL,
  body character varying(4000) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  read boolean NOT NULL,
  reference_id character varying(255) NOT NULL,
  title character varying(255) NOT NULL,
  type character varying(255) NOT NULL,
  user_id uuid NOT NULL,
  CONSTRAINT notifications_pkey PRIMARY KEY (id),
  CONSTRAINT ukqovhn0nrgb3xnyxviouy8j0ra UNIQUE (user_id, type, reference_id)
);

-- ----- payment_verifications -----
CREATE TABLE IF NOT EXISTS payment_verifications (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  payment_id uuid NOT NULL,
  receipt_file_name character varying(240),
  remarks character varying(1000),
  utr_number character varying(32),
  verification_status character varying(32) NOT NULL,
  verified_at timestamp(6) with time zone,
  verified_by uuid,
  CONSTRAINT payment_verifications_pkey PRIMARY KEY (id),
  CONSTRAINT payment_verifications_verification_status_check CHECK (verification_status::text = ANY (ARRAY['PENDING'::character varying, 'CAPTURED'::character varying, 'FAILED'::character varying, 'PENDING_VERIFICATION'::character varying, 'REJECTED'::character varying, 'REFUNDED'::character varying, 'CANCELLED'::character varying]::text[]))
);

-- ----- payments -----
CREATE TABLE IF NOT EXISTS payments (
  id uuid NOT NULL,
  amount_inr numeric(12,2) NOT NULL,
  amount_paise bigint NOT NULL,
  captured_at timestamp(6) with time zone,
  course_id uuid NOT NULL,
  course_title character varying(255) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  razorpay_order_id character varying(255),
  razorpay_payment_id character varying(255),
  status character varying(255) NOT NULL,
  student_email character varying(255) NOT NULL,
  student_id uuid NOT NULL,
  student_name character varying(255) NOT NULL,
  method character varying(24),
  plan_id uuid,
  plan_name character varying(80),
  receipt_file_name character varying(240),
  receipt_notes text,
  reference_code character varying(48),
  remarks character varying(1000),
  utr_number character varying(32),
  validity_days integer,
  verified_at timestamp(6) with time zone,
  verified_by uuid,
  razorpay_qr_id character varying(40),
  razorpay_qr_url character varying(1000),
  CONSTRAINT payments_pkey PRIMARY KEY (id),
  CONSTRAINT ukc3w49re3w3eiexjdnm9khcsd8 UNIQUE (razorpay_order_id),
  CONSTRAINT ukliyh20st89g8kyhemmywgishr UNIQUE (reference_code),
  CONSTRAINT payments_status_check CHECK (status::text = ANY (ARRAY['PENDING'::character varying::text, 'CAPTURED'::character varying::text, 'FAILED'::character varying::text]))
);

-- ----- question_options -----
CREATE TABLE IF NOT EXISTS question_options (
  id uuid NOT NULL,
  question_id uuid NOT NULL,
  option_value character varying(1000) NOT NULL,
  is_correct boolean NOT NULL,
  option_order integer NOT NULL,
  CONSTRAINT question_options_pkey PRIMARY KEY (id)
);

-- ----- questions -----
CREATE TABLE IF NOT EXISTS questions (
  id uuid NOT NULL,
  prompt character varying(2000) NOT NULL,
  sort_order integer NOT NULL,
  quiz_id uuid NOT NULL,
  CONSTRAINT questions_pkey PRIMARY KEY (id)
);

-- ----- quizzes -----
CREATE TABLE IF NOT EXISTS quizzes (
  id uuid NOT NULL,
  close_at timestamp(6) with time zone NOT NULL,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  created_by uuid NOT NULL,
  open_at timestamp(6) with time zone NOT NULL,
  subject_id uuid NOT NULL,
  time_limit_minutes integer NOT NULL,
  title character varying(255) NOT NULL,
  CONSTRAINT quizzes_pkey PRIMARY KEY (id)
);

-- ----- recordings -----
CREATE TABLE IF NOT EXISTS recordings (
  id uuid NOT NULL,
  class_id uuid,
  content_type character varying(255) NOT NULL,
  course_id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  file_name character varying(255) NOT NULL,
  object_key character varying(700) NOT NULL,
  size_bytes bigint NOT NULL,
  subject_id uuid NOT NULL,
  title character varying(255) NOT NULL,
  uploaded_by uuid NOT NULL,
  bucket character varying(120) NOT NULL,
  s3_location character varying(1000) NOT NULL,
  stored_file_id uuid NOT NULL,
  CONSTRAINT recordings_pkey PRIMARY KEY (id)
);

-- ----- refresh_tokens -----
CREATE TABLE IF NOT EXISTS refresh_tokens (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  expires_at timestamp(6) with time zone NOT NULL,
  token_hash character varying(64) NOT NULL,
  user_id uuid NOT NULL,
  CONSTRAINT refresh_tokens_pkey PRIMARY KEY (id),
  CONSTRAINT uko2mlirhldriil2y7krapq4frt UNIQUE (token_hash)
);

-- ----- schema_columns -----
CREATE TABLE IF NOT EXISTS schema_columns (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  table_name character varying(63) NOT NULL,
  column_name character varying(63) NOT NULL,
  data_type character varying(120) NOT NULL,
  character_maximum_length integer,
  numeric_precision integer,
  numeric_scale integer,
  is_nullable boolean NOT NULL,
  column_default text,
  ordinal_position integer NOT NULL,
  recorded_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT schema_columns_pkey PRIMARY KEY (id),
  CONSTRAINT schema_columns_table_column_uk UNIQUE (table_name, column_name)
);

-- ----- school_calendar_events -----
CREATE TABLE IF NOT EXISTS school_calendar_events (
  id uuid NOT NULL,
  title character varying(200) NOT NULL,
  event_date date NOT NULL,
  event_type character varying(32) NOT NULL,
  audience character varying(32) NOT NULL,
  description character varying(2000),
  created_by uuid NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT school_calendar_events_pkey PRIMARY KEY (id)
);

-- ----- school_extra_class_attendance -----
CREATE TABLE IF NOT EXISTS school_extra_class_attendance (
  id uuid NOT NULL,
  extra_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  present boolean DEFAULT false NOT NULL,
  marked_at timestamp with time zone,
  CONSTRAINT school_extra_class_attendance_pkey PRIMARY KEY (id),
  CONSTRAINT school_extra_class_attendance_uk UNIQUE (extra_class_id, student_user_id)
);

-- ----- school_extra_class_students -----
CREATE TABLE IF NOT EXISTS school_extra_class_students (
  id uuid NOT NULL,
  extra_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  CONSTRAINT school_extra_class_students_pkey PRIMARY KEY (id),
  CONSTRAINT school_extra_class_students_uk UNIQUE (extra_class_id, student_user_id)
);

-- ----- school_extra_classes -----
CREATE TABLE IF NOT EXISTS school_extra_classes (
  id uuid NOT NULL,
  class_id uuid NOT NULL,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  purpose character varying(40) NOT NULL,
  session_date date NOT NULL,
  start_time character varying(5) NOT NULL,
  end_time character varying(5) NOT NULL,
  room character varying(64),
  status character varying(20) DEFAULT 'SCHEDULED'::character varying NOT NULL,
  select_all_students boolean DEFAULT true NOT NULL,
  notify_students boolean DEFAULT true NOT NULL,
  notify_parents boolean DEFAULT true NOT NULL,
  notes character varying(1000),
  notified_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT school_extra_classes_pkey PRIMARY KEY (id)
);

-- ----- school_grade_classes -----
CREATE TABLE IF NOT EXISTS school_grade_classes (
  id uuid NOT NULL,
  academic_year character varying(16) NOT NULL,
  name character varying(120) NOT NULL,
  code character varying(32) NOT NULL,
  description character varying(500),
  max_students integer DEFAULT 150 NOT NULL,
  status character varying(16) DEFAULT 'ACTIVE'::character varying NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT school_grade_classes_pkey PRIMARY KEY (id),
  CONSTRAINT school_grade_classes_year_code_uk UNIQUE (academic_year, code),
  CONSTRAINT school_grade_classes_status_check CHECK (status::text = ANY (ARRAY['ACTIVE'::character varying, 'INACTIVE'::character varying, 'ARCHIVED'::character varying]::text[]))
);

-- ----- school_grade_sections -----
CREATE TABLE IF NOT EXISTS school_grade_sections (
  id uuid NOT NULL,
  class_id uuid NOT NULL,
  name character varying(64) NOT NULL,
  room character varying(64),
  max_capacity integer DEFAULT 50 NOT NULL,
  class_teacher_id uuid,
  status character varying(16) DEFAULT 'ACTIVE'::character varying NOT NULL,
  description character varying(500),
  display_name character varying(120),
  schedule_days character varying(80),
  schedule_summary character varying(120),
  CONSTRAINT school_grade_sections_pkey PRIMARY KEY (id),
  CONSTRAINT school_grade_sections_class_name_uk UNIQUE (class_id, name),
  CONSTRAINT school_grade_sections_status_check CHECK (status::text = ANY (ARRAY['ACTIVE'::character varying, 'INACTIVE'::character varying]::text[]))
);

-- ----- school_grade_subject_chapters -----
CREATE TABLE IF NOT EXISTS school_grade_subject_chapters (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  sort_order integer NOT NULL,
  subject_id uuid NOT NULL,
  title character varying(255) NOT NULL,
  CONSTRAINT school_grade_subject_chapters_pkey PRIMARY KEY (id)
);

-- ----- school_grade_subjects -----
CREATE TABLE IF NOT EXISTS school_grade_subjects (
  id uuid NOT NULL,
  class_id uuid NOT NULL,
  subject_name character varying(120) NOT NULL,
  weekly_periods integer DEFAULT 5 NOT NULL,
  max_marks integer DEFAULT 100 NOT NULL,
  pass_marks integer DEFAULT 33 NOT NULL,
  compulsory boolean DEFAULT true NOT NULL,
  subject_master_id uuid,
  subject_code character varying(32),
  subject_type character varying(16),
  duration_minutes integer,
  default_teacher_id uuid,
  description character varying(500),
  public_id character varying(32),
  CONSTRAINT school_grade_subjects_pkey PRIMARY KEY (id),
  CONSTRAINT school_grade_subjects_class_name_uk UNIQUE (class_id, subject_name)
);

-- ----- school_homework -----
CREATE TABLE IF NOT EXISTS school_homework (
  id uuid NOT NULL,
  class_id uuid NOT NULL,
  section_id uuid,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  title character varying(200) NOT NULL,
  instructions character varying(4000),
  due_at timestamp with time zone,
  status character varying(16) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT school_homework_pkey PRIMARY KEY (id)
);

-- ----- school_homework_submissions -----
CREATE TABLE IF NOT EXISTS school_homework_submissions (
  id uuid NOT NULL,
  homework_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  answer_text character varying(4000),
  status character varying(16) NOT NULL,
  marks integer,
  remarks character varying(1000),
  submitted_at timestamp with time zone,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT school_homework_submissions_pkey PRIMARY KEY (id)
);

-- ----- school_section_enrollments -----
CREATE TABLE IF NOT EXISTS school_section_enrollments (
  id uuid NOT NULL,
  section_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  status character varying(16) DEFAULT 'ACTIVE'::character varying NOT NULL,
  enrolled_at date DEFAULT CURRENT_DATE NOT NULL,
  CONSTRAINT school_section_enrollments_pkey PRIMARY KEY (id),
  CONSTRAINT school_section_enrollments_section_student_uk UNIQUE (section_id, student_user_id),
  CONSTRAINT school_section_enrollments_status_check CHECK (status::text = ANY (ARRAY['ACTIVE'::character varying, 'TRANSFERRED'::character varying, 'GRADUATED'::character varying, 'INACTIVE'::character varying]::text[]))
);

-- ----- school_section_subject_teachers -----
CREATE TABLE IF NOT EXISTS school_section_subject_teachers (
  id uuid NOT NULL,
  section_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  CONSTRAINT school_section_subject_teachers_pkey PRIMARY KEY (id),
  CONSTRAINT school_section_subject_teacher_uk UNIQUE (section_id, subject_id)
);

-- ----- school_section_teachers -----
CREATE TABLE IF NOT EXISTS school_section_teachers (
  id uuid NOT NULL,
  section_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  CONSTRAINT school_section_teachers_pkey PRIMARY KEY (id)
);

-- ----- school_student_leave -----
CREATE TABLE IF NOT EXISTS school_student_leave (
  id uuid NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  decided_at timestamp(6) with time zone,
  from_date date NOT NULL,
  leave_type character varying(32) NOT NULL,
  reason character varying(1000),
  status character varying(16) NOT NULL,
  student_user_id uuid NOT NULL,
  to_date date NOT NULL,
  CONSTRAINT school_student_leave_pkey PRIMARY KEY (id)
);

-- ----- school_student_notices -----
CREATE TABLE IF NOT EXISTS school_student_notices (
  id uuid NOT NULL,
  archived boolean NOT NULL,
  body character varying(2000) NOT NULL,
  category character varying(32) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  link character varying(160),
  read boolean NOT NULL,
  reference_id character varying(64),
  student_user_id uuid NOT NULL,
  title character varying(200) NOT NULL,
  CONSTRAINT school_student_notices_pkey PRIMARY KEY (id)
);

-- ----- school_student_subjects -----
CREATE TABLE IF NOT EXISTS school_student_subjects (
  id uuid NOT NULL,
  assigned_at timestamp(6) with time zone NOT NULL,
  section_id uuid,
  status character varying(16) NOT NULL,
  student_user_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  CONSTRAINT school_student_subjects_pkey PRIMARY KEY (id)
);

-- ----- school_subject_master -----
CREATE TABLE IF NOT EXISTS school_subject_master (
  id uuid NOT NULL,
  name character varying(120) NOT NULL,
  code character varying(32) NOT NULL,
  description character varying(500),
  CONSTRAINT school_subject_master_pkey PRIMARY KEY (id),
  CONSTRAINT school_subject_master_code_uk UNIQUE (code),
  CONSTRAINT school_subject_master_name_uk UNIQUE (name)
);

-- ----- staff_attendance -----
CREATE TABLE IF NOT EXISTS staff_attendance (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  day date NOT NULL,
  present boolean NOT NULL,
  CONSTRAINT staff_attendance_pkey PRIMARY KEY (id),
  CONSTRAINT staff_attendance_person_day_uk UNIQUE (person_id, day),
  CONSTRAINT ukooednogy7u7r7qda7dg291a20 UNIQUE (person_id, day)
);

-- ----- staff_performance -----
CREATE TABLE IF NOT EXISTS staff_performance (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  note character varying(2000) NOT NULL,
  rating integer NOT NULL,
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT staff_performance_pkey PRIMARY KEY (id),
  CONSTRAINT staff_performance_rating_check CHECK (rating >= 1 AND rating <= 5)
);

-- ----- staff_salary -----
CREATE TABLE IF NOT EXISTS staff_salary (
  id uuid NOT NULL,
  person_id uuid NOT NULL,
  month character varying(7) NOT NULL,
  amount numeric(12,2) NOT NULL,
  paid boolean NOT NULL,
  CONSTRAINT staff_salary_pkey PRIMARY KEY (id),
  CONSTRAINT staff_salary_person_month_uk UNIQUE (person_id, month),
  CONSTRAINT uk4sd43sswcucs1nsmowcpmlnun UNIQUE (person_id, month)
);

-- ----- stored_files -----
CREATE TABLE IF NOT EXISTS stored_files (
  id uuid NOT NULL,
  bucket character varying(120) NOT NULL,
  content_type character varying(255) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  file_name character varying(255) NOT NULL,
  kind character varying(40) NOT NULL,
  object_key character varying(700) NOT NULL,
  s3_location character varying(1000) NOT NULL,
  size_bytes bigint NOT NULL,
  uploaded_by uuid NOT NULL,
  CONSTRAINT stored_files_pkey PRIMARY KEY (id)
);

-- ----- student_academic_history -----
CREATE TABLE IF NOT EXISTS student_academic_history (
  id uuid NOT NULL,
  record_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  field_name character varying(64) NOT NULL,
  previous_value character varying(1000),
  new_value character varying(1000),
  created_at timestamp with time zone NOT NULL,
  CONSTRAINT student_academic_history_pkey PRIMARY KEY (id)
);

-- ----- student_academic_records -----
CREATE TABLE IF NOT EXISTS student_academic_records (
  id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  class_name character varying(120) NOT NULL,
  section_name character varying(32),
  subject_name character varying(120) NOT NULL,
  attendance_percent integer,
  test_marks integer,
  test_max integer,
  homework_status character varying(24),
  performance_band character varying(32),
  reading_skill character varying(32),
  writing_skill character varying(32),
  communication_skill character varying(32),
  participation character varying(32),
  behaviour character varying(32),
  remarks character varying(1000),
  improvement_areas character varying(500),
  recommended_activities character varying(500),
  updated_at timestamp with time zone NOT NULL,
  subject_id uuid,
  CONSTRAINT student_academic_records_pkey PRIMARY KEY (id)
);

-- ----- student_admissions -----
CREATE TABLE IF NOT EXISTS student_admissions (
  id uuid NOT NULL,
  full_name character varying(160) NOT NULL,
  phone character varying(30) NOT NULL,
  class_name character varying(120) NOT NULL,
  admission_date date NOT NULL,
  parent_name character varying(160) NOT NULL,
  parent_phone character varying(30) NOT NULL,
  admission_code character varying(24),
  CONSTRAINT student_admissions_pkey PRIMARY KEY (id),
  CONSTRAINT ukb069o9qa2srd3yrh7rwh67b8d UNIQUE (admission_code)
);

-- ----- student_answers -----
CREATE TABLE IF NOT EXISTS student_answers (
  id uuid NOT NULL,
  student_test_id uuid NOT NULL,
  question_id uuid NOT NULL,
  selected_answer character varying(4000),
  obtained_marks numeric(8,2),
  evaluation_status character varying(40) NOT NULL,
  teacher_comment character varying(2000),
  CONSTRAINT student_answers_pkey PRIMARY KEY (id),
  CONSTRAINT student_answers_question_uk UNIQUE (student_test_id, question_id),
  CONSTRAINT student_answers_eval_check CHECK (evaluation_status::text = ANY (ARRAY['PENDING'::character varying, 'SCORED'::character varying]::text[]))
);

-- ----- student_classes -----
CREATE TABLE IF NOT EXISTS student_classes (
  id uuid NOT NULL,
  student_id uuid NOT NULL,
  class_name character varying(120) NOT NULL,
  CONSTRAINT student_classes_pkey PRIMARY KEY (id),
  CONSTRAINT student_classes_student_id_key UNIQUE (student_id)
);

-- ----- student_content_progress -----
CREATE TABLE IF NOT EXISTS student_content_progress (
  id uuid NOT NULL,
  completed boolean NOT NULL,
  completion_percent integer NOT NULL,
  content_library_id uuid NOT NULL,
  position_seconds integer NOT NULL,
  student_id uuid NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  watched_seconds integer NOT NULL,
  CONSTRAINT student_content_progress_pkey PRIMARY KEY (id)
);

-- ----- student_enrollments -----
CREATE TABLE IF NOT EXISTS student_enrollments (
  id uuid NOT NULL,
  student_id uuid NOT NULL,
  institute character varying(160) NOT NULL,
  class_name character varying(40) NOT NULL,
  board character varying(40),
  school_name character varying(160),
  academic_session character varying(20) NOT NULL,
  subjects character varying(500),
  previous_qualification character varying(160),
  course_name character varying(160) NOT NULL,
  batch_name character varying(80),
  teacher_id uuid,
  admission_date date NOT NULL,
  course_start date,
  course_end date,
  enrollment_status character varying(20) NOT NULL,
  CONSTRAINT student_enrollments_pkey PRIMARY KEY (id),
  CONSTRAINT student_enrollments_student_id_key UNIQUE (student_id)
);

-- ----- student_fee_accounts -----
CREATE TABLE IF NOT EXISTS student_fee_accounts (
  id uuid NOT NULL,
  student_id uuid NOT NULL,
  total_fee numeric(12,2) NOT NULL,
  discount_type character varying(20) NOT NULL,
  discount_value numeric(12,2) NOT NULL,
  net_fee numeric(12,2) NOT NULL,
  amount_received numeric(12,2) NOT NULL,
  outstanding numeric(12,2) NOT NULL,
  payment_status character varying(20) NOT NULL,
  CONSTRAINT student_fee_accounts_pkey PRIMARY KEY (id),
  CONSTRAINT student_fee_accounts_student_id_key UNIQUE (student_id)
);

-- ----- student_fees -----
CREATE TABLE IF NOT EXISTS student_fees (
  id uuid NOT NULL,
  student_id uuid NOT NULL,
  month character varying(7) NOT NULL,
  amount numeric(12,2) NOT NULL,
  paid boolean NOT NULL,
  CONSTRAINT student_fees_pkey PRIMARY KEY (id),
  CONSTRAINT student_fees_student_month_uk UNIQUE (student_id, month),
  CONSTRAINT uktjlusmrwbo9t2r7i2cjbirwlq UNIQUE (student_id, month)
);

-- ----- student_guardians -----
CREATE TABLE IF NOT EXISTS student_guardians (
  id uuid NOT NULL,
  student_id uuid NOT NULL,
  full_name character varying(160) NOT NULL,
  phone character varying(30) NOT NULL,
  email character varying(160),
  CONSTRAINT student_guardians_pkey PRIMARY KEY (id),
  CONSTRAINT student_guardians_student_id_key UNIQUE (student_id)
);

-- ----- student_tests -----
CREATE TABLE IF NOT EXISTS student_tests (
  id uuid NOT NULL,
  test_id uuid NOT NULL,
  student_id uuid NOT NULL,
  student_name character varying(255) NOT NULL,
  attempt_number integer NOT NULL,
  started_at timestamp with time zone NOT NULL,
  expires_at timestamp with time zone NOT NULL,
  submitted_at timestamp with time zone,
  total_marks numeric(8,2) NOT NULL,
  obtained_marks numeric(8,2),
  status character varying(40) NOT NULL,
  CONSTRAINT student_tests_pkey PRIMARY KEY (id),
  CONSTRAINT student_tests_attempt_uk UNIQUE (test_id, student_id, attempt_number),
  CONSTRAINT student_tests_status_check CHECK (status::text = ANY (ARRAY['IN_PROGRESS'::character varying, 'SUBMITTED'::character varying, 'EVALUATED'::character varying]::text[]))
);

-- ----- students -----
CREATE TABLE IF NOT EXISTS students (
  id uuid NOT NULL,
  student_code character varying(20) NOT NULL,
  user_id uuid NOT NULL,
  username character varying(40) NOT NULL,
  full_name character varying(160) NOT NULL,
  date_of_birth date NOT NULL,
  gender character varying(20),
  email character varying(160),
  phone character varying(30) NOT NULL,
  alternate_phone character varying(30),
  address character varying(1000),
  state_name character varying(80),
  city character varying(80),
  pin_code character varying(10),
  photo_key character varying(300),
  photo_content_type character varying(80),
  account_status character varying(20) NOT NULL,
  created_at timestamp with time zone NOT NULL,
  map_location_link character varying(1000),
  latitude double precision,
  longitude double precision,
  CONSTRAINT students_pkey PRIMARY KEY (id),
  CONSTRAINT students_student_code_key UNIQUE (student_code),
  CONSTRAINT students_user_id_key UNIQUE (user_id),
  CONSTRAINT students_username_key UNIQUE (username)
);

-- ----- subjects -----
CREATE TABLE IF NOT EXISTS subjects (
  id uuid NOT NULL,
  course_id uuid NOT NULL,
  description character varying(2000),
  sort_order integer NOT NULL,
  title character varying(255) NOT NULL,
  CONSTRAINT subjects_pkey PRIMARY KEY (id)
);

-- ----- support_messages -----
CREATE TABLE IF NOT EXISTS support_messages (
  id uuid NOT NULL,
  owner_id uuid NOT NULL,
  owner_name character varying(255) NOT NULL,
  sender_id uuid NOT NULL,
  sender_name character varying(255) NOT NULL,
  from_support boolean NOT NULL,
  body character varying(2000) NOT NULL,
  sent_at timestamp with time zone NOT NULL,
  peer_id uuid,
  peer_name character varying(255),
  CONSTRAINT support_messages_pkey PRIMARY KEY (id)
);

-- ----- teacher_onboarding -----
CREATE TABLE IF NOT EXISTS teacher_onboarding (
  id uuid NOT NULL,
  full_name character varying(160) NOT NULL,
  phone character varying(30) NOT NULL,
  qualification character varying(160) NOT NULL,
  highest_qualification character varying(160) NOT NULL,
  joining_date date NOT NULL,
  end_date date,
  contract_type character varying(20) NOT NULL,
  teacher_code character varying(24),
  user_id uuid,
  CONSTRAINT teacher_onboarding_pkey PRIMARY KEY (id),
  CONSTRAINT uk3pxisgcv0ee2v9093wxsnobe2 UNIQUE (teacher_code),
  CONSTRAINT teacher_onboarding_contract_check CHECK (contract_type::text = ANY (ARRAY['CONTRACT'::character varying, 'PERMANENT'::character varying]::text[]))
);

-- ----- teacher_subjects -----
CREATE TABLE IF NOT EXISTS teacher_subjects (
  id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  subject_name character varying(120) NOT NULL,
  class_name character varying(120) NOT NULL,
  subject_id uuid,
  CONSTRAINT teacher_subjects_pkey PRIMARY KEY (id)
);

-- ----- test_questions -----
CREATE TABLE IF NOT EXISTS test_questions (
  id uuid NOT NULL,
  test_id uuid NOT NULL,
  question_text character varying(4000) NOT NULL,
  answer_type character varying(40) NOT NULL,
  marks numeric(8,2) NOT NULL,
  question_order integer NOT NULL,
  evaluation_mode character varying(40) NOT NULL,
  model_answer character varying(4000),
  CONSTRAINT test_questions_pkey PRIMARY KEY (id),
  CONSTRAINT test_questions_eval_check CHECK (evaluation_mode::text = ANY (ARRAY['MANUAL'::character varying, 'AUTO'::character varying]::text[])),
  CONSTRAINT test_questions_type_check CHECK (answer_type::text = ANY (ARRAY['RADIO'::character varying, 'CHECKBOX'::character varying, 'TEXTAREA'::character varying, 'DROPDOWN'::character varying]::text[]))
);

-- ----- tests -----
CREATE TABLE IF NOT EXISTS tests (
  id uuid NOT NULL,
  name character varying(255) NOT NULL,
  description character varying(4000),
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  total_questions integer NOT NULL,
  total_marks numeric(8,2) NOT NULL,
  passing_marks numeric(8,2),
  passing_percent numeric(5,2),
  duration_minutes integer NOT NULL,
  negative_marking boolean NOT NULL,
  negative_marks numeric(8,2) NOT NULL,
  max_attempts integer NOT NULL,
  shuffle_questions boolean NOT NULL,
  shuffle_answers boolean NOT NULL,
  show_correct_answers boolean NOT NULL,
  start_at timestamp with time zone NOT NULL,
  end_at timestamp with time zone NOT NULL,
  status character varying(40) NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamp with time zone NOT NULL,
  updated_at timestamp with time zone NOT NULL,
  menu_id uuid,
  class_name character varying(1000),
  CONSTRAINT tests_pkey PRIMARY KEY (id),
  CONSTRAINT tests_status_check CHECK (status::text = ANY (ARRAY['DRAFT'::character varying, 'PUBLISHED'::character varying, 'CLOSED'::character varying]::text[]))
);

-- ----- users -----
CREATE TABLE IF NOT EXISTS users (
  id uuid NOT NULL,
  active boolean NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  email character varying(255) NOT NULL,
  full_name character varying(255) NOT NULL,
  password_hash character varying(255) NOT NULL,
  phone character varying(255),
  role character varying(255) NOT NULL,
  public_id character varying(24),
  student_type character varying(16),
  CONSTRAINT users_pkey PRIMARY KEY (id),
  CONSTRAINT uk6dotkott2kjsp8vw4d0m25fb7 UNIQUE (email),
  CONSTRAINT uks24bux761rbgowsl7a4b386ba UNIQUE (public_id),
  CONSTRAINT users_role_check CHECK (role::text = ANY (ARRAY['SUPER_ADMIN'::character varying::text, 'ADMIN'::character varying::text, 'TEACHER'::character varying::text, 'STUDENT'::character varying::text])),
  CONSTRAINT users_student_type_check CHECK (student_type IS NULL OR (student_type::text = ANY (ARRAY['SCHOOL'::character varying, 'COACHING'::character varying]::text[])))
);

-- ----- video_upload_parts -----
CREATE TABLE IF NOT EXISTS video_upload_parts (
  id uuid NOT NULL,
  etag character varying(80),
  part_number integer NOT NULL,
  part_size bigint NOT NULL,
  session_id uuid NOT NULL,
  status character varying(24) NOT NULL,
  uploaded_at timestamp(6) with time zone,
  CONSTRAINT video_upload_parts_pkey PRIMARY KEY (id)
);

-- ----- video_upload_sessions -----
CREATE TABLE IF NOT EXISTS video_upload_sessions (
  id uuid NOT NULL,
  catalog_chapter_id uuid,
  catalog_course_id uuid,
  completed_at timestamp(6) with time zone,
  content_type character varying(255) NOT NULL,
  created_at timestamp(6) with time zone NOT NULL,
  description character varying(1000),
  file_name character varying(255) NOT NULL,
  file_size bigint NOT NULL,
  menu_file_id uuid,
  menu_id uuid,
  part_size bigint NOT NULL,
  s3bucket character varying(120) NOT NULL,
  s3object_key character varying(700) NOT NULL,
  status character varying(24) NOT NULL,
  teacher_id uuid NOT NULL,
  title character varying(255),
  total_parts integer NOT NULL,
  updated_at timestamp(6) with time zone NOT NULL,
  upload_id character varying(200) NOT NULL,
  catalog_subject_id uuid,
  content_library_id uuid,
  catalog_lesson_id uuid,
  catalog_preview boolean DEFAULT false NOT NULL,
  catalog_publish boolean DEFAULT true NOT NULL,
  upload_target character varying(24) DEFAULT 'MENU'::character varying NOT NULL,
  CONSTRAINT video_upload_sessions_pkey PRIMARY KEY (id),
  CONSTRAINT video_upload_sessions_status_check CHECK (status::text = ANY (ARRAY['INITIATED'::character varying, 'IN_PROGRESS'::character varying, 'PAUSED'::character varying, 'COMPLETED'::character varying, 'ABORTED'::character varying, 'FAILED'::character varying]::text[]))
);

-- ========== Indexes ==========

CREATE INDEX IF NOT EXISTS admission_sms_student_idx ON admission_sms USING btree (student_id, created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS app_menus_child_name_uk ON app_menus USING btree (parent_id, lower((name)::text)) WHERE (parent_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS app_menus_parent_idx ON app_menus USING btree (parent_id, sort_order);
CREATE UNIQUE INDEX IF NOT EXISTS app_menus_root_name_uk ON app_menus USING btree (lower((name)::text)) WHERE (parent_id IS NULL);
CREATE INDEX IF NOT EXISTS class_periods_subject_idx ON class_periods USING btree (subject_id);
CREATE INDEX IF NOT EXISTS class_periods_teacher_idx ON class_periods USING btree (teacher_id, start_time);
CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_answer_uk ON coaching_assignment_attachments USING btree (submission_id) WHERE ((kind)::text = 'ANSWER'::text);
CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_question_uk ON coaching_assignment_attachments USING btree (assignment_id) WHERE ((kind)::text = 'QUESTION'::text);
CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_thumbnail_uk ON coaching_assignment_attachments USING btree (assignment_id) WHERE ((kind)::text = 'THUMBNAIL'::text);
CREATE INDEX IF NOT EXISTS coaching_assignment_submissions_student_idx ON coaching_assignment_submissions USING btree (student_user_id, status);
CREATE INDEX IF NOT EXISTS coaching_assignments_section_idx ON coaching_assignments USING btree (section_id, status);
CREATE INDEX IF NOT EXISTS coaching_assignments_teacher_idx ON coaching_assignments USING btree (teacher_id, created_at DESC);
CREATE INDEX IF NOT EXISTS content_library_status_idx ON content_library USING btree (status, created_at DESC);
CREATE INDEX IF NOT EXISTS content_library_subject_idx ON content_library USING btree (catalog_subject_id);
CREATE INDEX IF NOT EXISTS course_chapters_course_idx ON course_chapters USING btree (course_id, sort_order);
CREATE INDEX IF NOT EXISTS course_lessons_course_idx ON course_lessons USING btree (course_id, sequence_no);
CREATE INDEX IF NOT EXISTS courses_catalog_section_idx ON courses USING btree (catalog_section_id);
CREATE INDEX IF NOT EXISTS hrm_announcements_created_idx ON hrm_announcements USING btree (created_at DESC);
CREATE INDEX IF NOT EXISTS hrm_leave_audit_request_idx ON hrm_leave_audit USING btree (request_id, created_at);
CREATE INDEX IF NOT EXISTS hrm_leave_days_person_idx ON hrm_leave_days USING btree (person_id, day);
CREATE INDEX IF NOT EXISTS hrm_leave_person_idx ON hrm_leave_requests USING btree (person_id, created_at DESC);
CREATE INDEX IF NOT EXISTS hrm_reviews_person_idx ON hrm_reviews USING btree (person_id, review_date DESC);
CREATE INDEX IF NOT EXISTS hrm_wfh_person_idx ON hrm_wfh_requests USING btree (person_id, created_at DESC);
CREATE INDEX IF NOT EXISTS learning_assignments_section_idx ON learning_assignments USING btree (section_id, status);
CREATE UNIQUE INDEX IF NOT EXISTS learning_plan_items_plan_seq_uk ON learning_plan_items USING btree (plan_id, sequence_no);
CREATE INDEX IF NOT EXISTS login_otps_destination_idx ON login_otps USING btree (destination, verified, created_at DESC);
CREATE INDEX IF NOT EXISTS menu_file_logs_menu_idx ON menu_file_logs USING btree (menu_id, created_at DESC);
CREATE INDEX IF NOT EXISTS menu_files_menu_idx ON menu_files USING btree (menu_id, created_at DESC);
CREATE INDEX IF NOT EXISTS question_options_question_idx ON question_options USING btree (question_id, option_order);
CREATE INDEX IF NOT EXISTS school_extra_class_students_class_idx ON school_extra_class_students USING btree (extra_class_id);
CREATE INDEX IF NOT EXISTS school_extra_classes_class_idx ON school_extra_classes USING btree (class_id, session_date);
CREATE INDEX IF NOT EXISTS school_extra_classes_teacher_idx ON school_extra_classes USING btree (teacher_id, session_date);
CREATE INDEX IF NOT EXISTS school_grade_sections_class_idx ON school_grade_sections USING btree (class_id);
CREATE INDEX IF NOT EXISTS school_grade_subject_chapters_subject_idx ON school_grade_subject_chapters USING btree (subject_id, sort_order);
CREATE INDEX IF NOT EXISTS school_grade_subjects_class_idx ON school_grade_subjects USING btree (class_id);
CREATE UNIQUE INDEX IF NOT EXISTS school_grade_subjects_code_uk ON school_grade_subjects USING btree (subject_code) WHERE (subject_code IS NOT NULL);
CREATE UNIQUE INDEX IF NOT EXISTS school_grade_subjects_public_id_uk ON school_grade_subjects USING btree (public_id) WHERE (public_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS school_section_enrollments_student_idx ON school_section_enrollments USING btree (student_user_id);
CREATE INDEX IF NOT EXISTS school_section_teachers_section_idx ON school_section_teachers USING btree (section_id);
CREATE INDEX IF NOT EXISTS school_section_teachers_teacher_idx ON school_section_teachers USING btree (teacher_id);
CREATE INDEX IF NOT EXISTS idx_school_leave_student ON school_student_leave USING btree (student_user_id, from_date);
CREATE INDEX IF NOT EXISTS idx_school_notices_student ON school_student_notices USING btree (student_user_id, created_at);
CREATE INDEX IF NOT EXISTS idx_school_notices_unread ON school_student_notices USING btree (student_user_id, read, archived);
CREATE INDEX IF NOT EXISTS school_student_subjects_student_idx ON school_student_subjects USING btree (student_user_id);
CREATE INDEX IF NOT EXISTS school_student_subjects_subject_idx ON school_student_subjects USING btree (subject_id);
CREATE INDEX IF NOT EXISTS staff_performance_person_idx ON staff_performance USING btree (person_id, created_at DESC);
CREATE INDEX IF NOT EXISTS student_tests_test_idx ON student_tests USING btree (test_id, submitted_at DESC);
CREATE INDEX IF NOT EXISTS support_messages_owner_idx ON support_messages USING btree (owner_id, sent_at);
CREATE INDEX IF NOT EXISTS support_messages_pair_idx ON support_messages USING btree (owner_id, peer_id, sent_at);
CREATE INDEX IF NOT EXISTS teacher_subjects_teacher_idx ON teacher_subjects USING btree (teacher_id);
CREATE INDEX IF NOT EXISTS test_questions_test_idx ON test_questions USING btree (test_id, question_order);
CREATE INDEX IF NOT EXISTS tests_course_idx ON tests USING btree (course_id, status);
CREATE INDEX IF NOT EXISTS tests_teacher_idx ON tests USING btree (teacher_id, created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS users_public_id_uk ON users USING btree (public_id) WHERE (public_id IS NOT NULL);
CREATE UNIQUE INDEX IF NOT EXISTS video_upload_parts_session_part_idx ON video_upload_parts USING btree (session_id, part_number);
CREATE INDEX IF NOT EXISTS video_upload_sessions_teacher_idx ON video_upload_sessions USING btree (teacher_id, status, updated_at DESC);

-- ========== Foreign keys ==========

ALTER TABLE answer_options ADD CONSTRAINT fkfapodm8kfiu9a9a4o2r43rcgp FOREIGN KEY (question_id) REFERENCES questions(id);
ALTER TABLE app_menus ADD CONSTRAINT app_menus_parent_fk FOREIGN KEY (parent_id) REFERENCES app_menus(id);
ALTER TABLE menu_file_logs ADD CONSTRAINT menu_file_logs_menu_file_id_fkey FOREIGN KEY (menu_file_id) REFERENCES menu_files(id);
ALTER TABLE menu_file_logs ADD CONSTRAINT menu_file_logs_menu_id_fkey FOREIGN KEY (menu_id) REFERENCES app_menus(id);
ALTER TABLE menu_files ADD CONSTRAINT menu_files_menu_id_fkey FOREIGN KEY (menu_id) REFERENCES app_menus(id);
ALTER TABLE question_options ADD CONSTRAINT question_options_question_id_fkey FOREIGN KEY (question_id) REFERENCES test_questions(id);
ALTER TABLE questions ADD CONSTRAINT fkn3gvco4b0kewxc0bywf1igfms FOREIGN KEY (quiz_id) REFERENCES quizzes(id);
ALTER TABLE student_answers ADD CONSTRAINT student_answers_question_id_fkey FOREIGN KEY (question_id) REFERENCES test_questions(id);
ALTER TABLE student_answers ADD CONSTRAINT student_answers_student_test_id_fkey FOREIGN KEY (student_test_id) REFERENCES student_tests(id);
ALTER TABLE student_tests ADD CONSTRAINT student_tests_test_id_fkey FOREIGN KEY (test_id) REFERENCES tests(id);
ALTER TABLE test_questions ADD CONSTRAINT test_questions_test_id_fkey FOREIGN KEY (test_id) REFERENCES tests(id);

-- ========== Event trigger ==========

DROP EVENT TRIGGER IF EXISTS schema_columns_ddl;
CREATE EVENT TRIGGER schema_columns_ddl
ON ddl_command_end
WHEN TAG IN ('CREATE TABLE', 'ALTER TABLE', 'DROP TABLE')
EXECUTE FUNCTION schema_columns_on_ddl();

SELECT refresh_schema_columns();

