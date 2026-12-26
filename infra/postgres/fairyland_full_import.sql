-- =============================================================================
-- Fairyland PostgreSQL import file (schema only)
-- =============================================================================
-- Compatible with PostgreSQL 14+.
-- This file uses plain SQL only, so it can be:
--   1. Run in psql
--   2. Pasted into pgAdmin / DBeaver Query Tool
--   3. Imported with a SQL file import
--
-- Create the database first if needed:
--   CREATE DATABASE fairylandb;
-- Then connect to fairylandb and run this file.
--
-- psql:
--   psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_import.sql
--
-- Windows Docker (no local psql):
--   Get-Content infra\postgres\fairyland_import.sql | docker exec -i fairyland-postgres-1 psql -U fairyland -d fairylandb
-- =============================================================================

SET client_min_messages TO WARNING;
-- Full fairylandb schema, from an empty database through the column catalog.
-- Fresh Docker volumes run this after init.sql. On an existing database, run:
--   psql -U fairyland -d fairylandb -f schema.sql
-- Create-table statements are skipped when the table already exists.
-- schema_columns holds one row per column. Adding or dropping a column
-- updates that table through the event trigger at the bottom of this file.


CREATE TABLE IF NOT EXISTS users (
  id uuid PRIMARY KEY,
  email varchar(255) NOT NULL UNIQUE,
  password_hash varchar(255) NOT NULL,
  full_name varchar(255) NOT NULL,
  phone varchar(255),
  role varchar(255) NOT NULL,
  active boolean NOT NULL,
  created_at timestamptz NOT NULL,
  CONSTRAINT users_role_check CHECK (role IN ('SUPER_ADMIN', 'ADMIN', 'TEACHER', 'STUDENT'))
);

ALTER TABLE users ADD COLUMN IF NOT EXISTS student_type varchar(16);
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_student_type_check;
ALTER TABLE users ADD CONSTRAINT users_student_type_check
  CHECK (student_type IS NULL OR student_type IN ('SCHOOL', 'COACHING'));
ALTER TABLE users ADD COLUMN IF NOT EXISTS public_id varchar(24);
CREATE UNIQUE INDEX IF NOT EXISTS users_public_id_uk ON users (public_id) WHERE public_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS refresh_tokens (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL,
  token_hash varchar(64) NOT NULL UNIQUE,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS login_otps (
  id uuid PRIMARY KEY,
  destination varchar(255) NOT NULL,
  channel varchar(16) NOT NULL,
  otp_hash varchar(64) NOT NULL,
  expires_at timestamptz NOT NULL,
  verified boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL,
  verified_at timestamptz
);

CREATE INDEX IF NOT EXISTS login_otps_destination_idx ON login_otps (destination, verified, created_at DESC);

CREATE TABLE IF NOT EXISTS courses (
  id uuid PRIMARY KEY,
  title varchar(255) NOT NULL,
  description varchar(4000),
  price_inr numeric(12, 2) NOT NULL,
  start_at timestamptz NOT NULL,
  end_at timestamptz NOT NULL,
  published boolean NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS subjects (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  title varchar(255) NOT NULL,
  description varchar(2000),
  sort_order integer NOT NULL
);

CREATE TABLE IF NOT EXISTS course_teachers (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  subject_id uuid
);

CREATE TABLE IF NOT EXISTS enrollments (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  student_id uuid NOT NULL,
  payment_id uuid NOT NULL UNIQUE,
  enrolled_at timestamptz NOT NULL,
  CONSTRAINT enrollments_course_student_uk UNIQUE (course_id, student_id)
);

CREATE TABLE IF NOT EXISTS announcements (
  id uuid PRIMARY KEY,
  title varchar(255) NOT NULL,
  body varchar(4000) NOT NULL,
  audience varchar(255) NOT NULL,
  course_id uuid,
  subject_id uuid,
  created_by uuid NOT NULL,
  created_by_name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL,
  CONSTRAINT announcements_audience_check CHECK (audience IN ('ALL', 'COURSE', 'SUBJECT'))
);

CREATE TABLE IF NOT EXISTS materials (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  title varchar(255) NOT NULL,
  file_name varchar(255) NOT NULL,
  object_key varchar(700) NOT NULL,
  bucket varchar(120) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  stored_file_id uuid NOT NULL,
  folder_id uuid,
  description varchar(1000),
  cover_bucket varchar(120),
  cover_object_key varchar(700),
  cover_s3_location varchar(1000),
  cover_content_type varchar(255),
  cover_stored_file_id uuid,
  content_type varchar(255) NOT NULL,
  size_bytes bigint NOT NULL,
  uploaded_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS payments (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL,
  student_name varchar(255) NOT NULL,
  student_email varchar(255) NOT NULL,
  course_id uuid NOT NULL,
  course_title varchar(255) NOT NULL,
  amount_inr numeric(12, 2) NOT NULL,
  amount_paise bigint NOT NULL,
  status varchar(255) NOT NULL,
  razorpay_order_id varchar(255) UNIQUE,
  razorpay_payment_id varchar(255),
  razorpay_qr_id varchar(40),
  razorpay_qr_url varchar(1000),
  created_at timestamptz NOT NULL,
  captured_at timestamptz,
  CONSTRAINT payments_status_check CHECK (status IN ('PENDING', 'CAPTURED', 'FAILED'))
);

CREATE TABLE IF NOT EXISTS live_classes (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  title varchar(255) NOT NULL,
  start_at timestamptz NOT NULL,
  end_at timestamptz NOT NULL,
  teacher_id uuid NOT NULL,
  topic varchar(255),
  description varchar(2000),
  class_name varchar(120),
  section_name varchar(64),
  access_type varchar(24),
  status varchar(24),
  student_selection varchar(24),
  recording_enabled boolean,
  chat_enabled boolean,
  started_at timestamptz,
  ended_at timestamptz,
  reminder_sent boolean NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS recordings (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  class_id uuid,
  title varchar(255) NOT NULL,
  file_name varchar(255) NOT NULL,
  object_key varchar(700) NOT NULL,
  bucket varchar(120) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  stored_file_id uuid NOT NULL,
  content_type varchar(255) NOT NULL,
  size_bytes bigint NOT NULL,
  uploaded_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS download_logs (
  id uuid PRIMARY KEY,
  recording_id uuid NOT NULL,
  user_id uuid NOT NULL,
  title varchar(255) NOT NULL,
  downloaded_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS stored_files (
  id uuid PRIMARY KEY,
  bucket varchar(120) NOT NULL,
  object_key varchar(700) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  file_name varchar(255) NOT NULL,
  content_type varchar(255) NOT NULL,
  size_bytes bigint NOT NULL,
  uploaded_by uuid NOT NULL,
  kind varchar(40) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS quizzes (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  title varchar(255) NOT NULL,
  open_at timestamptz NOT NULL,
  close_at timestamptz NOT NULL,
  time_limit_minutes integer NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS questions (
  id uuid PRIMARY KEY,
  quiz_id uuid NOT NULL REFERENCES quizzes (id),
  prompt varchar(2000) NOT NULL,
  sort_order integer NOT NULL
);

CREATE TABLE IF NOT EXISTS answer_options (
  id uuid PRIMARY KEY,
  question_id uuid NOT NULL REFERENCES questions (id),
  text varchar(1000) NOT NULL,
  correct boolean NOT NULL,
  sort_order integer NOT NULL
);

CREATE TABLE IF NOT EXISTS attempts (
  id uuid PRIMARY KEY,
  quiz_id uuid NOT NULL,
  student_id uuid NOT NULL,
  student_name varchar(255) NOT NULL,
  score integer NOT NULL,
  total integer NOT NULL,
  started_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL,
  submitted_at timestamptz,
  CONSTRAINT attempts_quiz_student_uk UNIQUE (quiz_id, student_id)
);

CREATE TABLE IF NOT EXISTS tests (
  id uuid PRIMARY KEY,
  name varchar(255) NOT NULL,
  description varchar(4000),
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  menu_id uuid,
  class_name varchar(1000),
  teacher_id uuid NOT NULL,
  total_questions integer NOT NULL,
  total_marks numeric(8, 2) NOT NULL,
  passing_marks numeric(8, 2),
  passing_percent numeric(5, 2),
  duration_minutes integer NOT NULL,
  negative_marking boolean NOT NULL,
  negative_marks numeric(8, 2) NOT NULL,
  max_attempts integer NOT NULL,
  shuffle_questions boolean NOT NULL,
  shuffle_answers boolean NOT NULL,
  show_correct_answers boolean NOT NULL,
  start_at timestamptz NOT NULL,
  end_at timestamptz NOT NULL,
  status varchar(40) NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT tests_status_check CHECK (status IN ('DRAFT', 'PUBLISHED', 'CLOSED'))
);

CREATE INDEX IF NOT EXISTS tests_course_idx ON tests (course_id, status);
CREATE INDEX IF NOT EXISTS tests_teacher_idx ON tests (teacher_id, created_at DESC);

CREATE TABLE IF NOT EXISTS test_questions (
  id uuid PRIMARY KEY,
  test_id uuid NOT NULL REFERENCES tests (id),
  question_text varchar(4000) NOT NULL,
  answer_type varchar(40) NOT NULL,
  marks numeric(8, 2) NOT NULL,
  question_order integer NOT NULL,
  evaluation_mode varchar(40) NOT NULL,
  model_answer varchar(4000),
  CONSTRAINT test_questions_type_check CHECK (answer_type IN ('RADIO', 'CHECKBOX', 'TEXTAREA', 'DROPDOWN')),
  CONSTRAINT test_questions_eval_check CHECK (evaluation_mode IN ('MANUAL', 'AUTO'))
);

CREATE INDEX IF NOT EXISTS test_questions_test_idx ON test_questions (test_id, question_order);

CREATE TABLE IF NOT EXISTS question_options (
  id uuid PRIMARY KEY,
  question_id uuid NOT NULL REFERENCES test_questions (id),
  option_value varchar(1000) NOT NULL,
  is_correct boolean NOT NULL,
  option_order integer NOT NULL
);

CREATE INDEX IF NOT EXISTS question_options_question_idx ON question_options (question_id, option_order);

CREATE TABLE IF NOT EXISTS student_tests (
  id uuid PRIMARY KEY,
  test_id uuid NOT NULL REFERENCES tests (id),
  student_id uuid NOT NULL,
  student_name varchar(255) NOT NULL,
  attempt_number integer NOT NULL,
  started_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL,
  submitted_at timestamptz,
  total_marks numeric(8, 2) NOT NULL,
  obtained_marks numeric(8, 2),
  status varchar(40) NOT NULL,
  CONSTRAINT student_tests_status_check CHECK (status IN ('IN_PROGRESS', 'SUBMITTED', 'EVALUATED')),
  CONSTRAINT student_tests_attempt_uk UNIQUE (test_id, student_id, attempt_number)
);

CREATE INDEX IF NOT EXISTS student_tests_test_idx ON student_tests (test_id, submitted_at DESC);

CREATE TABLE IF NOT EXISTS student_answers (
  id uuid PRIMARY KEY,
  student_test_id uuid NOT NULL REFERENCES student_tests (id),
  question_id uuid NOT NULL REFERENCES test_questions (id),
  selected_answer varchar(4000),
  obtained_marks numeric(8, 2),
  evaluation_status varchar(40) NOT NULL,
  teacher_comment varchar(2000),
  CONSTRAINT student_answers_question_uk UNIQUE (student_test_id, question_id),
  CONSTRAINT student_answers_eval_check CHECK (evaluation_status IN ('PENDING', 'SCORED'))
);

CREATE TABLE IF NOT EXISTS chat_messages (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  sender_id uuid NOT NULL,
  sender_name varchar(255) NOT NULL,
  body varchar(2000) NOT NULL,
  sent_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS support_messages (
  id uuid PRIMARY KEY,
  owner_id uuid NOT NULL,
  owner_name varchar(255) NOT NULL,
  sender_id uuid NOT NULL,
  sender_name varchar(255) NOT NULL,
  from_support boolean NOT NULL,
  peer_id uuid,
  peer_name varchar(255),
  body varchar(2000) NOT NULL,
  sent_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS support_messages_owner_idx ON support_messages (owner_id, sent_at);
CREATE INDEX IF NOT EXISTS support_messages_pair_idx ON support_messages (owner_id, peer_id, sent_at);

CREATE TABLE IF NOT EXISTS content_folders (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  parent_id uuid,
  name varchar(80) NOT NULL,
  s3prefix varchar(1000) NOT NULL,
  bucket varchar(120) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS app_menus (
  id uuid PRIMARY KEY,
  parent_id uuid,
  name varchar(80) NOT NULL,
  description varchar(1000),
  class_name varchar(40),
  show_description boolean NOT NULL,
  image_bucket varchar(120),
  image_object_key varchar(700),
  image_s3_location varchar(1000),
  image_content_type varchar(255),
  image_stored_file_id uuid,
  sort_order integer NOT NULL,
  depth integer NOT NULL,
  path_label varchar(1000) NOT NULL,
  s3_prefix varchar(1000) NOT NULL,
  bucket varchar(120) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT app_menus_parent_fk FOREIGN KEY (parent_id) REFERENCES app_menus (id),
  CONSTRAINT app_menus_depth_check CHECK (depth >= 0 AND depth < 8)
);

CREATE UNIQUE INDEX IF NOT EXISTS app_menus_root_name_uk ON app_menus (lower(name)) WHERE parent_id IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS app_menus_child_name_uk ON app_menus (parent_id, lower(name)) WHERE parent_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS app_menus_parent_idx ON app_menus (parent_id, sort_order);

CREATE TABLE IF NOT EXISTS menu_files (
  id uuid PRIMARY KEY,
  menu_id uuid NOT NULL REFERENCES app_menus (id),
  menu_path varchar(1000) NOT NULL,
  title varchar(255) NOT NULL,
  description varchar(1000),
  image_bucket varchar(120),
  image_object_key varchar(700),
  image_s3_location varchar(1000),
  image_content_type varchar(255),
  file_name varchar(255) NOT NULL,
  object_key varchar(700) NOT NULL,
  bucket varchar(120) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  stored_file_id uuid NOT NULL,
  content_type varchar(255) NOT NULL,
  size_bytes bigint NOT NULL,
  kind varchar(40) NOT NULL,
  uploaded_by uuid NOT NULL,
  created_at timestamptz NOT NULL,
  CONSTRAINT menu_files_kind_check CHECK (kind IN ('VIDEO', 'PDF', 'FILE'))
);

CREATE INDEX IF NOT EXISTS menu_files_menu_idx ON menu_files (menu_id, created_at DESC);

CREATE TABLE IF NOT EXISTS menu_file_logs (
  id uuid PRIMARY KEY,
  menu_file_id uuid NOT NULL REFERENCES menu_files (id),
  menu_id uuid NOT NULL REFERENCES app_menus (id),
  menu_path varchar(1000) NOT NULL,
  file_title varchar(255) NOT NULL,
  user_id uuid NOT NULL,
  user_name varchar(255) NOT NULL,
  action varchar(40) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS menu_file_logs_menu_idx ON menu_file_logs (menu_id, created_at DESC);

CREATE TABLE IF NOT EXISTS notifications (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL,
  type varchar(255) NOT NULL,
  reference_id varchar(255) NOT NULL,
  title varchar(255) NOT NULL,
  body varchar(4000) NOT NULL,
  "read" boolean NOT NULL,
  created_at timestamptz NOT NULL,
  CONSTRAINT notifications_user_type_ref_uk UNIQUE (user_id, type, reference_id)
);

-- One row for every column in public. This table is included in its own catalog.
CREATE TABLE IF NOT EXISTS schema_columns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  table_name varchar(63) NOT NULL,
  column_name varchar(63) NOT NULL,
  data_type varchar(120) NOT NULL,
  character_maximum_length integer,
  numeric_precision integer,
  numeric_scale integer,
  is_nullable boolean NOT NULL,
  column_default text,
  ordinal_position integer NOT NULL,
  recorded_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT schema_columns_table_column_uk UNIQUE (table_name, column_name)
);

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

DROP EVENT TRIGGER IF EXISTS schema_columns_ddl;
CREATE EVENT TRIGGER schema_columns_ddl
ON ddl_command_end
WHEN TAG IN ('CREATE TABLE', 'ALTER TABLE', 'DROP TABLE')
EXECUTE FUNCTION schema_columns_on_ddl();

ALTER TABLE materials ADD COLUMN IF NOT EXISTS folder_id uuid;
ALTER TABLE materials ADD COLUMN IF NOT EXISTS description varchar(1000);
ALTER TABLE materials ADD COLUMN IF NOT EXISTS cover_bucket varchar(120);
ALTER TABLE materials ADD COLUMN IF NOT EXISTS cover_object_key varchar(700);
ALTER TABLE materials ADD COLUMN IF NOT EXISTS cover_s3_location varchar(1000);
ALTER TABLE materials ADD COLUMN IF NOT EXISTS cover_content_type varchar(255);
ALTER TABLE materials ADD COLUMN IF NOT EXISTS cover_stored_file_id uuid;
ALTER TABLE tests ADD COLUMN IF NOT EXISTS menu_id uuid;
ALTER TABLE tests ADD COLUMN IF NOT EXISTS class_name varchar(1000);
ALTER TABLE app_menus ADD COLUMN IF NOT EXISTS class_name varchar(40);
ALTER TABLE app_menus ADD COLUMN IF NOT EXISTS route_path varchar(500);
ALTER TABLE menu_files ADD COLUMN IF NOT EXISTS description varchar(1000);
ALTER TABLE menu_files ADD COLUMN IF NOT EXISTS image_bucket varchar(120);
ALTER TABLE menu_files ADD COLUMN IF NOT EXISTS image_object_key varchar(700);
ALTER TABLE menu_files ADD COLUMN IF NOT EXISTS image_s3_location varchar(1000);
ALTER TABLE menu_files ADD COLUMN IF NOT EXISTS image_content_type varchar(255);
ALTER TABLE support_messages ADD COLUMN IF NOT EXISTS peer_id uuid;
ALTER TABLE support_messages ADD COLUMN IF NOT EXISTS peer_name varchar(255);

CREATE TABLE IF NOT EXISTS video_upload_sessions (
  id uuid PRIMARY KEY,
  upload_id varchar(200) NOT NULL,
  s3_bucket varchar(120) NOT NULL,
  s3_object_key varchar(700) NOT NULL,
  file_name varchar(500) NOT NULL,
  file_size bigint NOT NULL,
  content_type varchar(255) NOT NULL,
  part_size bigint NOT NULL,
  total_parts integer NOT NULL,
  teacher_id uuid NOT NULL,
  menu_id uuid,
  upload_target varchar(24) NOT NULL DEFAULT 'MENU',
  content_library_id uuid,
  catalog_subject_id uuid,
  catalog_course_id uuid,
  catalog_chapter_id uuid,
  catalog_lesson_id uuid,
  catalog_preview boolean NOT NULL DEFAULT false,
  catalog_publish boolean NOT NULL DEFAULT true,
  title varchar(255),
  description varchar(1000),
  menu_file_id uuid,
  status varchar(24) NOT NULL,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  completed_at timestamptz
);

CREATE TABLE IF NOT EXISTS video_upload_parts (
  id uuid PRIMARY KEY,
  session_id uuid NOT NULL REFERENCES video_upload_sessions (id) ON DELETE CASCADE,
  part_number integer NOT NULL,
  etag varchar(80),
  part_size bigint NOT NULL,
  status varchar(24) NOT NULL,
  uploaded_at timestamptz
);

CREATE INDEX IF NOT EXISTS video_upload_sessions_teacher_idx ON video_upload_sessions (teacher_id, status, updated_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS video_upload_parts_session_part_idx ON video_upload_parts (session_id, part_number);

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'content_folders' AND column_name = 's3_prefix'
  ) AND NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'content_folders' AND column_name = 's3prefix'
  ) THEN
    ALTER TABLE content_folders RENAME COLUMN s3_prefix TO s3prefix;
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS teacher_subjects (
  id uuid PRIMARY KEY,
  teacher_id uuid NOT NULL,
  subject_id uuid,
  subject_name varchar(120) NOT NULL,
  class_name varchar(120) NOT NULL
);

ALTER TABLE teacher_subjects ADD COLUMN IF NOT EXISTS subject_id uuid;

CREATE INDEX IF NOT EXISTS teacher_subjects_teacher_idx ON teacher_subjects (teacher_id);

CREATE TABLE IF NOT EXISTS class_periods (
  id uuid PRIMARY KEY,
  teacher_id uuid NOT NULL,
  subject_id uuid,
  subject_name varchar(120) NOT NULL,
  class_name varchar(120) NOT NULL,
  section_name varchar(64),
  start_time varchar(5) NOT NULL,
  end_time varchar(5) NOT NULL,
  days varchar(64),
  room varchar(64),
  status varchar(16)
);

ALTER TABLE class_periods ADD COLUMN IF NOT EXISTS section_name varchar(64);
ALTER TABLE class_periods ADD COLUMN IF NOT EXISTS days varchar(64);
ALTER TABLE class_periods ADD COLUMN IF NOT EXISTS room varchar(64);
ALTER TABLE class_periods ADD COLUMN IF NOT EXISTS status varchar(16);
ALTER TABLE class_periods ADD COLUMN IF NOT EXISTS subject_id uuid;

CREATE INDEX IF NOT EXISTS class_periods_teacher_idx ON class_periods (teacher_id, start_time);
CREATE INDEX IF NOT EXISTS class_periods_subject_idx ON class_periods (subject_id);

CREATE TABLE IF NOT EXISTS staff_attendance (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  day date NOT NULL,
  present boolean NOT NULL,
  CONSTRAINT staff_attendance_person_day_uk UNIQUE (person_id, day)
);

CREATE TABLE IF NOT EXISTS staff_performance (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  note varchar(2000) NOT NULL,
  rating integer NOT NULL,
  created_at timestamptz NOT NULL,
  CONSTRAINT staff_performance_rating_check CHECK (rating >= 1 AND rating <= 5)
);

CREATE INDEX IF NOT EXISTS staff_performance_person_idx ON staff_performance (person_id, created_at DESC);

CREATE TABLE IF NOT EXISTS staff_salary (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  month varchar(7) NOT NULL,
  amount numeric(12, 2) NOT NULL,
  paid boolean NOT NULL,
  CONSTRAINT staff_salary_person_month_uk UNIQUE (person_id, month)
);

CREATE TABLE IF NOT EXISTS student_classes (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL UNIQUE,
  class_name varchar(120) NOT NULL
);

CREATE TABLE IF NOT EXISTS student_fees (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL,
  month varchar(7) NOT NULL,
  amount numeric(12, 2) NOT NULL,
  paid boolean NOT NULL,
  CONSTRAINT student_fees_student_month_uk UNIQUE (student_id, month)
);

CREATE TABLE IF NOT EXISTS teacher_onboarding (
  id uuid PRIMARY KEY,
  teacher_code varchar(24) UNIQUE,
  full_name varchar(160) NOT NULL,
  phone varchar(30) NOT NULL,
  qualification varchar(160) NOT NULL,
  highest_qualification varchar(160) NOT NULL,
  joining_date date NOT NULL,
  end_date date,
  contract_type varchar(20) NOT NULL,
  CONSTRAINT teacher_onboarding_contract_check CHECK (contract_type IN ('CONTRACT', 'PERMANENT'))
);

CREATE TABLE IF NOT EXISTS student_admissions (
  id uuid PRIMARY KEY,
  admission_code varchar(24) UNIQUE,
  full_name varchar(160) NOT NULL,
  phone varchar(30) NOT NULL,
  class_name varchar(120) NOT NULL,
  admission_date date NOT NULL,
  parent_name varchar(160) NOT NULL,
  parent_phone varchar(30) NOT NULL
);

CREATE TABLE IF NOT EXISTS menu_rights (
  id uuid PRIMARY KEY,
  menu_key varchar(80) NOT NULL UNIQUE,
  menu_name varchar(120) NOT NULL,
  assigned integer NOT NULL DEFAULT 1,
  sort_order integer NOT NULL DEFAULT 0,
  CONSTRAINT menu_rights_assigned_check CHECK (assigned IN (0, 1))
);

CREATE SEQUENCE IF NOT EXISTS student_code_seq START 1;
CREATE SEQUENCE IF NOT EXISTS teacher_code_seq START 1;
CREATE SEQUENCE IF NOT EXISTS admission_code_seq START 1;
CREATE SEQUENCE IF NOT EXISTS user_public_id_seq START 1;

CREATE TABLE IF NOT EXISTS students (
  id uuid PRIMARY KEY,
  student_code varchar(20) NOT NULL UNIQUE,
  user_id uuid NOT NULL UNIQUE,
  username varchar(40) NOT NULL UNIQUE,
  full_name varchar(160) NOT NULL,
  date_of_birth date NOT NULL,
  gender varchar(20),
  email varchar(160),
  phone varchar(30) NOT NULL,
  alternate_phone varchar(30),
  address varchar(1000),
  state_name varchar(80),
  city varchar(80),
  pin_code varchar(10),
  map_location_link varchar(1000),
  latitude double precision,
  longitude double precision,
  photo_key varchar(300),
  photo_content_type varchar(80),
  account_status varchar(20) NOT NULL,
  created_at timestamptz NOT NULL
);

ALTER TABLE students ADD COLUMN IF NOT EXISTS map_location_link varchar(1000);
ALTER TABLE students ADD COLUMN IF NOT EXISTS latitude double precision;
ALTER TABLE students ADD COLUMN IF NOT EXISTS longitude double precision;

CREATE TABLE IF NOT EXISTS student_guardians (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL UNIQUE,
  full_name varchar(160) NOT NULL,
  phone varchar(30) NOT NULL,
  email varchar(160)
);

CREATE TABLE IF NOT EXISTS student_enrollments (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL UNIQUE,
  institute varchar(160) NOT NULL,
  class_name varchar(40) NOT NULL,
  board varchar(40),
  school_name varchar(160),
  academic_session varchar(20) NOT NULL,
  subjects varchar(500),
  previous_qualification varchar(160),
  course_name varchar(160) NOT NULL,
  batch_name varchar(80),
  teacher_id uuid,
  admission_date date NOT NULL,
  course_start date,
  course_end date,
  enrollment_status varchar(20) NOT NULL
);

CREATE TABLE IF NOT EXISTS student_fee_accounts (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL UNIQUE,
  total_fee numeric(12, 2) NOT NULL,
  discount_type varchar(20) NOT NULL,
  discount_value numeric(12, 2) NOT NULL,
  net_fee numeric(12, 2) NOT NULL,
  amount_received numeric(12, 2) NOT NULL,
  outstanding numeric(12, 2) NOT NULL,
  payment_status varchar(20) NOT NULL
);

CREATE TABLE IF NOT EXISTS admission_sms (
  id uuid PRIMARY KEY,
  student_id uuid NOT NULL,
  from_number varchar(20) NOT NULL,
  to_number varchar(20) NOT NULL,
  body varchar(500) NOT NULL,
  status varchar(20) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS admission_sms_student_idx ON admission_sms (student_id, created_at DESC);

CREATE TABLE IF NOT EXISTS hrm_attendance (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  day date NOT NULL,
  in_time time,
  out_time time,
  status varchar(20) NOT NULL,
  check_in_latitude double precision,
  check_in_longitude double precision,
  server_distance_meters integer,
  location_verified boolean,
  check_out_latitude double precision,
  check_out_longitude double precision,
  check_out_distance_meters integer,
  check_out_location_verified boolean,
  wifi_verified boolean,
  reported_wifi_ssid varchar(160),
  verification_note varchar(500),
  CONSTRAINT hrm_attendance_person_day_uk UNIQUE (person_id, day)
);

CREATE TABLE IF NOT EXISTS hrm_school_site (
  id uuid PRIMARY KEY,
  school_name varchar(160) NOT NULL,
  latitude double precision NOT NULL,
  longitude double precision NOT NULL,
  radius_meters integer NOT NULL,
  updated_at timestamptz NOT NULL,
  updated_by varchar(160)
);

CREATE TABLE IF NOT EXISTS hrm_leave_requests (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  person_name varchar(160) NOT NULL,
  leave_type varchar(40) NOT NULL,
  from_date date NOT NULL,
  to_date date NOT NULL,
  reason varchar(500),
  status varchar(20) NOT NULL,
  approver_remarks varchar(500),
  public_code varchar(20),
  department varchar(80),
  original_from_date date,
  original_to_date date,
  approved_from_date date,
  approved_to_date date,
  manager_status varchar(20),
  manager_remarks varchar(500),
  manager_id uuid,
  manager_name varchar(160),
  manager_acted_at timestamptz,
  admin_override boolean NOT NULL DEFAULT false,
  last_actor_id uuid,
  last_actor_name varchar(160),
  created_at timestamptz NOT NULL,
  updated_at timestamptz
);

CREATE INDEX IF NOT EXISTS hrm_leave_person_idx ON hrm_leave_requests (person_id, created_at DESC);

CREATE TABLE IF NOT EXISTS hrm_leave_days (
  id uuid PRIMARY KEY,
  request_id uuid NOT NULL,
  person_id uuid NOT NULL,
  day date NOT NULL,
  day_status varchar(20) NOT NULL,
  CONSTRAINT hrm_leave_days_request_day_uk UNIQUE (request_id, day)
);

CREATE INDEX IF NOT EXISTS hrm_leave_days_person_idx ON hrm_leave_days (person_id, day);

CREATE TABLE IF NOT EXISTS hrm_leave_audit (
  id uuid PRIMARY KEY,
  request_id uuid NOT NULL,
  action varchar(40) NOT NULL,
  actor_id uuid NOT NULL,
  actor_name varchar(160) NOT NULL,
  actor_role varchar(40) NOT NULL,
  admin_override boolean NOT NULL DEFAULT false,
  previous_status varchar(20),
  new_status varchar(20),
  previous_from_date date,
  previous_to_date date,
  new_from_date date,
  new_to_date date,
  reason varchar(800),
  notified_employee boolean NOT NULL DEFAULT false,
  notified_manager boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS hrm_leave_audit_request_idx ON hrm_leave_audit (request_id, created_at);

CREATE TABLE IF NOT EXISTS hrm_leave_balance_tx (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  leave_type varchar(40) NOT NULL,
  year integer NOT NULL,
  delta_days integer NOT NULL,
  request_id uuid,
  reason varchar(200),
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS hrm_wfh_requests (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  person_name varchar(160) NOT NULL,
  from_date date NOT NULL,
  to_date date NOT NULL,
  note varchar(500),
  notify_to varchar(160),
  status varchar(20) NOT NULL,
  approver_remarks varchar(500),
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS hrm_wfh_person_idx ON hrm_wfh_requests (person_id, created_at DESC);

CREATE TABLE IF NOT EXISTS hrm_holidays (
  id uuid PRIMARY KEY,
  holiday_date date NOT NULL,
  reason varchar(200) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS hrm_posts (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  author_name varchar(160) NOT NULL,
  body varchar(1000) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS hrm_reviews (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  review_date date NOT NULL,
  rating integer NOT NULL,
  strengths varchar(500),
  improvements varchar(500),
  manager_remarks varchar(500),
  created_at timestamptz NOT NULL,
  CONSTRAINT hrm_reviews_rating_check CHECK (rating >= 1 AND rating <= 5)
);

CREATE INDEX IF NOT EXISTS hrm_reviews_person_idx ON hrm_reviews (person_id, review_date DESC);

CREATE TABLE IF NOT EXISTS hrm_leave_policies (
  id uuid PRIMARY KEY,
  name varchar(40) NOT NULL UNIQUE,
  days integer NOT NULL,
  sort_order integer NOT NULL
);

CREATE TABLE IF NOT EXISTS hrm_announcements (
  id uuid PRIMARY KEY,
  title varchar(160) NOT NULL,
  body varchar(1000) NOT NULL,
  author_name varchar(160) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS hrm_announcements_created_idx ON hrm_announcements (created_at DESC);

CREATE TABLE IF NOT EXISTS school_grade_classes (
  id uuid PRIMARY KEY,
  academic_year varchar(16) NOT NULL,
  name varchar(120) NOT NULL,
  code varchar(32) NOT NULL,
  description varchar(500),
  max_students int NOT NULL DEFAULT 150,
  status varchar(16) NOT NULL DEFAULT 'ACTIVE',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT school_grade_classes_status_check CHECK (status IN ('ACTIVE', 'INACTIVE', 'ARCHIVED')),
  CONSTRAINT school_grade_classes_year_code_uk UNIQUE (academic_year, code)
);

CREATE TABLE IF NOT EXISTS school_grade_sections (
  id uuid PRIMARY KEY,
  class_id uuid NOT NULL,
  name varchar(64) NOT NULL,
  display_name varchar(120),
  schedule_summary varchar(120),
  schedule_days varchar(80),
  description varchar(500),
  room varchar(64),
  max_capacity int NOT NULL DEFAULT 50,
  class_teacher_id uuid,
  status varchar(16) NOT NULL DEFAULT 'ACTIVE',
  CONSTRAINT school_grade_sections_status_check CHECK (status IN ('ACTIVE', 'INACTIVE')),
  CONSTRAINT school_grade_sections_class_name_uk UNIQUE (class_id, name)
);

CREATE INDEX IF NOT EXISTS school_grade_sections_class_idx ON school_grade_sections (class_id);

CREATE TABLE IF NOT EXISTS school_subject_master (
  id uuid PRIMARY KEY,
  name varchar(120) NOT NULL,
  code varchar(32) NOT NULL,
  description varchar(500),
  CONSTRAINT school_subject_master_code_uk UNIQUE (code),
  CONSTRAINT school_subject_master_name_uk UNIQUE (name)
);

CREATE TABLE IF NOT EXISTS school_grade_subjects (
  id uuid PRIMARY KEY,
  class_id uuid NOT NULL,
  subject_master_id uuid,
  subject_name varchar(120) NOT NULL,
  subject_code varchar(32),
  subject_type varchar(16) NOT NULL DEFAULT 'REGULAR',
  weekly_periods int NOT NULL DEFAULT 5,
  duration_minutes int NOT NULL DEFAULT 40,
  default_teacher_id uuid,
  description varchar(500),
  max_marks int NOT NULL DEFAULT 100,
  pass_marks int NOT NULL DEFAULT 33,
  compulsory boolean NOT NULL DEFAULT true,
  CONSTRAINT school_grade_subjects_class_name_uk UNIQUE (class_id, subject_name),
  CONSTRAINT school_grade_subjects_type_check CHECK (subject_type IN ('REGULAR', 'EXTRA'))
);

CREATE INDEX IF NOT EXISTS school_grade_subjects_class_idx ON school_grade_subjects (class_id);

ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS subject_master_id uuid;
ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS subject_code varchar(32);
ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS subject_type varchar(16) NOT NULL DEFAULT 'REGULAR';
ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS duration_minutes int NOT NULL DEFAULT 40;
ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS default_teacher_id uuid;
ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS description varchar(500);
ALTER TABLE school_grade_subjects ADD COLUMN IF NOT EXISTS public_id varchar(32);

CREATE SEQUENCE IF NOT EXISTS school_grade_subject_public_id_seq START 1;
CREATE UNIQUE INDEX IF NOT EXISTS school_grade_subjects_public_id_uk ON school_grade_subjects (public_id) WHERE public_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS school_grade_subjects_code_uk ON school_grade_subjects (subject_code) WHERE subject_code IS NOT NULL;

CREATE TABLE IF NOT EXISTS school_grade_subject_chapters (
  id uuid PRIMARY KEY,
  subject_id uuid NOT NULL REFERENCES school_grade_subjects (id) ON DELETE CASCADE,
  title varchar(255) NOT NULL,
  sort_order integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS school_grade_subject_chapters_subject_idx ON school_grade_subject_chapters (subject_id, sort_order);

CREATE TABLE IF NOT EXISTS school_section_subject_teachers (
  id uuid PRIMARY KEY,
  section_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  CONSTRAINT school_section_subject_teacher_uk UNIQUE (section_id, subject_id)
);

CREATE TABLE IF NOT EXISTS school_section_enrollments (
  id uuid PRIMARY KEY,
  section_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  status varchar(16) NOT NULL DEFAULT 'ACTIVE',
  enrolled_at date NOT NULL DEFAULT CURRENT_DATE,
  CONSTRAINT school_section_enrollments_status_check CHECK (status IN ('ACTIVE', 'TRANSFERRED', 'GRADUATED', 'INACTIVE')),
  CONSTRAINT school_section_enrollments_section_student_uk UNIQUE (section_id, student_user_id)
);

CREATE INDEX IF NOT EXISTS school_section_enrollments_student_idx ON school_section_enrollments (student_user_id);

CREATE TABLE IF NOT EXISTS school_section_teachers (
  id uuid PRIMARY KEY,
  section_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  CONSTRAINT school_section_teachers_uk UNIQUE (section_id, teacher_id)
);

CREATE INDEX IF NOT EXISTS school_section_teachers_section_idx ON school_section_teachers (section_id);
CREATE INDEX IF NOT EXISTS school_section_teachers_teacher_idx ON school_section_teachers (teacher_id);

ALTER TABLE courses ADD COLUMN IF NOT EXISTS catalog_section_id uuid;
CREATE INDEX IF NOT EXISTS courses_catalog_section_idx ON courses (catalog_section_id);

CREATE TABLE IF NOT EXISTS school_student_subjects (
  id uuid PRIMARY KEY,
  student_user_id uuid NOT NULL,
  subject_id uuid NOT NULL,
  section_id uuid,
  status varchar(16) NOT NULL DEFAULT 'ACTIVE',
  assigned_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT school_student_subjects_status_check CHECK (status IN ('ACTIVE', 'INACTIVE')),
  CONSTRAINT school_student_subjects_student_subject_uk UNIQUE (student_user_id, subject_id)
);

CREATE INDEX IF NOT EXISTS school_student_subjects_student_idx ON school_student_subjects (student_user_id);
CREATE INDEX IF NOT EXISTS school_student_subjects_subject_idx ON school_student_subjects (subject_id);

CREATE TABLE IF NOT EXISTS school_extra_classes (
  id uuid PRIMARY KEY,
  class_id uuid NOT NULL,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  purpose varchar(40) NOT NULL,
  session_date date NOT NULL,
  start_time varchar(5) NOT NULL,
  end_time varchar(5) NOT NULL,
  room varchar(64),
  status varchar(20) NOT NULL DEFAULT 'SCHEDULED',
  select_all_students boolean NOT NULL DEFAULT true,
  notify_students boolean NOT NULL DEFAULT true,
  notify_parents boolean NOT NULL DEFAULT true,
  notes varchar(1000),
  notified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT school_extra_classes_purpose_check CHECK (purpose IN ('REVISION', 'REMEDIAL', 'DOUBT', 'EXAM_PREP')),
  CONSTRAINT school_extra_classes_status_check CHECK (status IN ('SCHEDULED', 'COMPLETED', 'CANCELLED', 'RESCHEDULED'))
);

CREATE INDEX IF NOT EXISTS school_extra_classes_class_idx ON school_extra_classes (class_id, session_date);
CREATE INDEX IF NOT EXISTS school_extra_classes_teacher_idx ON school_extra_classes (teacher_id, session_date);

CREATE TABLE IF NOT EXISTS school_extra_class_students (
  id uuid PRIMARY KEY,
  extra_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  CONSTRAINT school_extra_class_students_uk UNIQUE (extra_class_id, student_user_id)
);

CREATE INDEX IF NOT EXISTS school_extra_class_students_class_idx ON school_extra_class_students (extra_class_id);

CREATE TABLE IF NOT EXISTS school_extra_class_attendance (
  id uuid PRIMARY KEY,
  extra_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  present boolean NOT NULL DEFAULT false,
  marked_at timestamptz,
  CONSTRAINT school_extra_class_attendance_uk UNIQUE (extra_class_id, student_user_id)
);

CREATE TABLE IF NOT EXISTS class_schedule_history (
  id uuid PRIMARY KEY,
  period_id uuid,
  teacher_id uuid,
  action varchar(24) NOT NULL,
  class_name varchar(120),
  subject_id uuid,
  subject_name varchar(120),
  previous_start varchar(5),
  previous_end varchar(5),
  previous_days varchar(64),
  new_start varchar(5),
  new_end varchar(5),
  new_days varchar(64),
  changed_by uuid,
  changed_at timestamptz NOT NULL,
  note varchar(500)
);

CREATE TABLE IF NOT EXISTS class_assignment_requests (
  id uuid PRIMARY KEY,
  teacher_id uuid NOT NULL,
  class_name varchar(120) NOT NULL,
  section_name varchar(32),
  subject_id uuid,
  subject_name varchar(120) NOT NULL,
  start_time varchar(5) NOT NULL,
  end_time varchar(5) NOT NULL,
  days varchar(64),
  room varchar(64),
  status varchar(16) NOT NULL,
  requested_at timestamptz NOT NULL,
  reviewed_at timestamptz,
  reviewer_id uuid,
  note varchar(500)
);

CREATE TABLE IF NOT EXISTS assignment_settings (
  id uuid PRIMARY KEY,
  allow_self_assign boolean NOT NULL DEFAULT true,
  require_admin_approval boolean NOT NULL DEFAULT true,
  max_classes_per_teacher int NOT NULL DEFAULT 8,
  max_hours_per_day int NOT NULL DEFAULT 6
);

CREATE TABLE IF NOT EXISTS student_academic_records (
  id uuid PRIMARY KEY,
  student_user_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  class_name varchar(120) NOT NULL,
  section_name varchar(32),
  subject_id uuid,
  subject_name varchar(120) NOT NULL,
  attendance_percent int,
  test_marks int,
  test_max int,
  homework_status varchar(24),
  performance_band varchar(32),
  reading_skill varchar(32),
  writing_skill varchar(32),
  communication_skill varchar(32),
  participation varchar(32),
  behaviour varchar(32),
  remarks varchar(1000),
  improvement_areas varchar(500),
  recommended_activities varchar(500),
  updated_at timestamptz NOT NULL
);

ALTER TABLE class_schedule_history ADD COLUMN IF NOT EXISTS subject_id uuid;
ALTER TABLE class_assignment_requests ADD COLUMN IF NOT EXISTS subject_id uuid;
ALTER TABLE student_academic_records ADD COLUMN IF NOT EXISTS subject_id uuid;

CREATE TABLE IF NOT EXISTS student_academic_history (
  id uuid PRIMARY KEY,
  record_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  field_name varchar(64) NOT NULL,
  previous_value varchar(1000),
  new_value varchar(1000),
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS school_homework (
  id uuid PRIMARY KEY,
  class_id uuid NOT NULL,
  section_id uuid,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  title varchar(200) NOT NULL,
  instructions varchar(4000),
  due_at timestamptz,
  status varchar(16) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS school_homework_submissions (
  id uuid PRIMARY KEY,
  homework_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  answer_text varchar(4000),
  status varchar(16) NOT NULL,
  marks int,
  remarks varchar(1000),
  submitted_at timestamptz,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS school_calendar_events (
  id uuid PRIMARY KEY,
  title varchar(200) NOT NULL,
  event_date date NOT NULL,
  event_type varchar(32) NOT NULL,
  audience varchar(32) NOT NULL,
  description varchar(2000),
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS live_class_students (
  id uuid PRIMARY KEY,
  live_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  status varchar(24) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS live_class_messages (
  id uuid PRIMARY KEY,
  live_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  teacher_id uuid NOT NULL,
  parent_message_id uuid,
  sender_type varchar(16) NOT NULL,
  body varchar(2000) NOT NULL,
  student_name varchar(120),
  answered boolean NOT NULL,
  message_status varchar(24) NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS live_class_attendance (
  id uuid PRIMARY KEY,
  live_class_id uuid NOT NULL,
  student_user_id uuid NOT NULL,
  joined_at timestamptz NOT NULL,
  left_at timestamptz,
  duration_seconds bigint NOT NULL
);

CREATE TABLE IF NOT EXISTS catalog_subjects (
  id uuid PRIMARY KEY,
  title varchar(120) NOT NULL,
  description varchar(2000),
  code varchar(32),
  sort_order integer NOT NULL,
  published boolean NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

ALTER TABLE courses ADD COLUMN IF NOT EXISTS catalog_subject_id uuid;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS approval_status varchar(24);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS class_name varchar(120);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS section_name varchar(32);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS subject_code varchar(64);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS list_price_inr numeric(12, 2);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS free boolean NOT NULL DEFAULT false;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS discount_enabled boolean NOT NULL DEFAULT false;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS lifetime boolean NOT NULL DEFAULT false;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS validity_days integer;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS validity_months integer;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS banner_url varchar(1000);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS language varchar(64);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS objectives varchar(4000);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS live_classes_per_week integer;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS lecture_count integer;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS duration_label varchar(64);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS teacher_display_name varchar(120);
ALTER TABLE courses ADD COLUMN IF NOT EXISTS study_materials_included boolean NOT NULL DEFAULT true;
ALTER TABLE courses ADD COLUMN IF NOT EXISTS assignments_included boolean NOT NULL DEFAULT true;
ALTER TABLE enrollments ADD COLUMN IF NOT EXISTS plan_id uuid;
ALTER TABLE enrollments ADD COLUMN IF NOT EXISTS expires_at timestamptz;
ALTER TABLE enrollments ADD COLUMN IF NOT EXISTS status varchar(32);
ALTER TABLE enrollments ADD COLUMN IF NOT EXISTS activated_at timestamptz;
ALTER TABLE enrollments ADD COLUMN IF NOT EXISTS last_expiry_notice_days integer;

CREATE TABLE IF NOT EXISTS course_chapters (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  title varchar(255) NOT NULL,
  description varchar(2000),
  sort_order integer NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS course_chapters_course_idx ON course_chapters (course_id, sort_order);

CREATE TABLE IF NOT EXISTS course_lessons (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  chapter_id uuid,
  title varchar(255) NOT NULL,
  description varchar(4000),
  source_type varchar(24) NOT NULL,
  object_key varchar(700),
  external_url varchar(1000),
  thumbnail_url varchar(1000),
  duration_seconds integer,
  sequence_no integer NOT NULL,
  preview boolean NOT NULL,
  status varchar(24) NOT NULL,
  publish_at timestamptz,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS course_lessons_course_idx ON course_lessons (course_id, sequence_no);

CREATE TABLE IF NOT EXISTS lesson_progress (
  id uuid PRIMARY KEY,
  lesson_id uuid NOT NULL,
  course_id uuid NOT NULL,
  student_id uuid NOT NULL,
  position_seconds integer NOT NULL,
  completed boolean NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT lesson_progress_student_uk UNIQUE (lesson_id, student_id)
);

-- LMS: central content library (draft → approved → published via assignments)
CREATE TABLE IF NOT EXISTS content_library (
  id uuid PRIMARY KEY,
  title varchar(255) NOT NULL,
  description varchar(4000),
  content_type varchar(24) NOT NULL,
  catalog_subject_id uuid,
  topic_label varchar(200),
  object_key varchar(700) NOT NULL,
  bucket varchar(120) NOT NULL,
  s3_location varchar(1000) NOT NULL,
  file_name varchar(500) NOT NULL,
  content_mime varchar(255) NOT NULL,
  size_bytes bigint NOT NULL,
  duration_seconds integer,
  status varchar(24) NOT NULL DEFAULT 'DRAFT',
  uploaded_by uuid NOT NULL,
  approved_by uuid,
  approved_at timestamptz,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT content_library_status_check CHECK (status IN ('DRAFT', 'APPROVED', 'ARCHIVED'))
);

CREATE INDEX IF NOT EXISTS content_library_status_idx ON content_library (status, created_at DESC);
CREATE INDEX IF NOT EXISTS content_library_subject_idx ON content_library (catalog_subject_id);

CREATE TABLE IF NOT EXISTS learning_plans (
  id uuid PRIMARY KEY,
  title varchar(255) NOT NULL,
  description varchar(4000),
  catalog_subject_id uuid,
  catalog_course_id uuid,
  status varchar(24) NOT NULL DEFAULT 'DRAFT',
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT learning_plans_status_check CHECK (status IN ('DRAFT', 'PUBLISHED', 'ARCHIVED'))
);

CREATE TABLE IF NOT EXISTS learning_plan_items (
  id uuid PRIMARY KEY,
  plan_id uuid NOT NULL REFERENCES learning_plans (id) ON DELETE CASCADE,
  sequence_no integer NOT NULL,
  content_library_id uuid REFERENCES content_library (id),
  course_lesson_id uuid,
  item_type varchar(24) NOT NULL,
  title varchar(255) NOT NULL,
  mandatory boolean NOT NULL DEFAULT true,
  available_from timestamptz,
  available_until timestamptz,
  CONSTRAINT learning_plan_items_type_check CHECK (item_type IN ('VIDEO', 'PDF', 'NOTES', 'TEST', 'ASSIGNMENT', 'LIVE', 'EXTERNAL'))
);

CREATE UNIQUE INDEX IF NOT EXISTS learning_plan_items_plan_seq_uk ON learning_plan_items (plan_id, sequence_no);

CREATE TABLE IF NOT EXISTS learning_assignments (
  id uuid PRIMARY KEY,
  plan_id uuid NOT NULL REFERENCES learning_plans (id),
  title varchar(255) NOT NULL,
  section_id uuid,
  course_id uuid,
  status varchar(24) NOT NULL DEFAULT 'DRAFT',
  start_at timestamptz,
  end_at timestamptz,
  created_by uuid NOT NULL,
  published_at timestamptz,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT learning_assignments_status_check CHECK (status IN ('DRAFT', 'PUBLISHED', 'ARCHIVED'))
);

CREATE INDEX IF NOT EXISTS learning_assignments_section_idx ON learning_assignments (section_id, status);

CREATE TABLE IF NOT EXISTS learning_assignment_teachers (
  id uuid PRIMARY KEY,
  assignment_id uuid NOT NULL REFERENCES learning_assignments (id) ON DELETE CASCADE,
  teacher_id uuid NOT NULL,
  CONSTRAINT learning_assignment_teachers_uk UNIQUE (assignment_id, teacher_id)
);

CREATE TABLE IF NOT EXISTS learning_assignment_students (
  id uuid PRIMARY KEY,
  assignment_id uuid NOT NULL REFERENCES learning_assignments (id) ON DELETE CASCADE,
  student_user_id uuid NOT NULL,
  CONSTRAINT learning_assignment_students_uk UNIQUE (assignment_id, student_user_id)
);

CREATE TABLE IF NOT EXISTS student_content_progress (
  id uuid PRIMARY KEY,
  content_library_id uuid NOT NULL,
  student_id uuid NOT NULL,
  position_seconds integer NOT NULL DEFAULT 0,
  watched_seconds integer NOT NULL DEFAULT 0,
  completion_percent integer NOT NULL DEFAULT 0,
  completed boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL,
  CONSTRAINT student_content_progress_uk UNIQUE (content_library_id, student_id)
);

ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS upload_target varchar(24) NOT NULL DEFAULT 'MENU';
ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS content_library_id uuid;
ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_subject_id uuid;
ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_lesson_id uuid;
ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_preview boolean NOT NULL DEFAULT false;
ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_publish boolean NOT NULL DEFAULT true;
ALTER TABLE video_upload_sessions ALTER COLUMN menu_id DROP NOT NULL;
ALTER TABLE course_lessons ADD COLUMN IF NOT EXISTS content_library_id uuid;

CREATE TABLE IF NOT EXISTS coaching_assignments (
  id uuid PRIMARY KEY,
  title varchar(200) NOT NULL,
  instructions varchar(4000),
  class_id uuid NOT NULL,
  section_id uuid,
  subject_id uuid,
  teacher_id uuid NOT NULL,
  max_marks integer NOT NULL DEFAULT 50,
  pass_marks integer NOT NULL DEFAULT 20,
  due_at timestamptz,
  status varchar(16) NOT NULL DEFAULT 'PUBLISHED',
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL,
  updated_at timestamptz NOT NULL,
  CONSTRAINT coaching_assignments_status_check CHECK (status IN ('DRAFT', 'PUBLISHED', 'ARCHIVED'))
);

CREATE INDEX IF NOT EXISTS coaching_assignments_section_idx ON coaching_assignments (section_id, status);
CREATE INDEX IF NOT EXISTS coaching_assignments_teacher_idx ON coaching_assignments (teacher_id, created_at DESC);

CREATE TABLE IF NOT EXISTS coaching_assignment_submissions (
  id uuid PRIMARY KEY,
  assignment_id uuid NOT NULL REFERENCES coaching_assignments (id) ON DELETE CASCADE,
  student_user_id uuid NOT NULL,
  answer_text varchar(8000),
  status varchar(16) NOT NULL DEFAULT 'PENDING',
  marks integer,
  feedback varchar(2000),
  viewed_at timestamptz,
  submitted_at timestamptz,
  graded_at timestamptz,
  created_at timestamptz NOT NULL,
  CONSTRAINT coaching_assignment_submissions_uk UNIQUE (assignment_id, student_user_id),
  CONSTRAINT coaching_assignment_submissions_status_check CHECK (status IN ('PENDING', 'SUBMITTED', 'EVALUATED'))
);

CREATE INDEX IF NOT EXISTS coaching_assignment_submissions_student_idx ON coaching_assignment_submissions (student_user_id, status);

CREATE TABLE IF NOT EXISTS coaching_assignment_attachments (
  id uuid PRIMARY KEY,
  assignment_id uuid NOT NULL REFERENCES coaching_assignments (id) ON DELETE CASCADE,
  submission_id uuid REFERENCES coaching_assignment_submissions (id) ON DELETE CASCADE,
  kind varchar(16) NOT NULL,
  file_name varchar(255) NOT NULL,
  content_type varchar(128),
  size_bytes bigint NOT NULL,
  bucket varchar(128),
  object_key varchar(512) NOT NULL,
  s3_location varchar(512),
  uploaded_by uuid,
  created_at timestamptz NOT NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_question_uk
  ON coaching_assignment_attachments (assignment_id)
  WHERE kind = 'QUESTION';

CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_answer_uk
  ON coaching_assignment_attachments (submission_id)
  WHERE kind = 'ANSWER';

CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_thumbnail_uk
  ON coaching_assignment_attachments (assignment_id)
  WHERE kind = 'THUMBNAIL';

CREATE TABLE IF NOT EXISTS course_pricing_plans (
  id uuid PRIMARY KEY,
  course_id uuid NOT NULL,
  name varchar(80) NOT NULL,
  amount_inr numeric(12, 2) NOT NULL,
  validity_days integer NOT NULL,
  recommended boolean NOT NULL
);

CREATE TABLE IF NOT EXISTS enrollment_audit (
  id uuid PRIMARY KEY,
  enrollment_id uuid NOT NULL,
  actor_id uuid,
  action varchar(40) NOT NULL,
  remarks varchar(1000),
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS payment_verifications (
  id uuid PRIMARY KEY,
  payment_id uuid NOT NULL,
  utr_number varchar(32),
  receipt_file_name varchar(240),
  verification_status varchar(32) NOT NULL,
  verified_by uuid,
  remarks varchar(1000),
  verified_at timestamptz,
  created_at timestamptz NOT NULL,
  CONSTRAINT payment_verifications_status_check CHECK (
    verification_status IN ('PENDING', 'CAPTURED', 'FAILED', 'PENDING_VERIFICATION', 'REJECTED', 'REFUNDED', 'CANCELLED')
  )
);

CREATE TABLE IF NOT EXISTS hrm_attendance_corrections (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  person_name varchar(160) NOT NULL,
  day date NOT NULL,
  requested_in time,
  requested_out time,
  reason varchar(500),
  status varchar(20) NOT NULL,
  admin_remarks varchar(500),
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS hrm_objectives (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  owner_name varchar(120) NOT NULL,
  title varchar(500) NOT NULL,
  objective_type varchar(40) NOT NULL,
  timeframe varchar(20) NOT NULL,
  status varchar(40) NOT NULL,
  weight_percent integer NOT NULL,
  visibility varchar(20) NOT NULL,
  due_date date NOT NULL,
  progress_percent integer NOT NULL,
  target_percent integer NOT NULL,
  tags varchar(300),
  key_results varchar(4000),
  initiatives varchar(4000),
  created_at timestamptz NOT NULL
);

CREATE TABLE IF NOT EXISTS hrm_wifi_challenge (
  id uuid PRIMARY KEY,
  person_id uuid NOT NULL,
  token varchar(64) NOT NULL UNIQUE,
  expires_at timestamptz NOT NULL,
  consumed boolean NOT NULL,
  reported_ssid varchar(255)
);

CREATE TABLE IF NOT EXISTS school_student_leave (
  id uuid PRIMARY KEY,
  student_user_id uuid NOT NULL,
  leave_type varchar(32) NOT NULL,
  from_date date NOT NULL,
  to_date date NOT NULL,
  reason varchar(1000),
  status varchar(16) NOT NULL,
  created_at timestamptz NOT NULL,
  decided_at timestamptz
);

CREATE INDEX IF NOT EXISTS idx_school_leave_student ON school_student_leave (student_user_id, from_date);

CREATE TABLE IF NOT EXISTS school_student_notices (
  id uuid PRIMARY KEY,
  student_user_id uuid NOT NULL,
  category varchar(32) NOT NULL,
  title varchar(200) NOT NULL,
  body varchar(2000) NOT NULL,
  link varchar(160),
  reference_id varchar(64),
  read boolean NOT NULL,
  archived boolean NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_school_notices_student ON school_student_notices (student_user_id, created_at);
CREATE INDEX IF NOT EXISTS idx_school_notices_unread ON school_student_notices (student_user_id, read, archived);

SELECT refresh_schema_columns();

-- Optional demo INSERTs: run infra/postgres/dataSchema.sql and infra/postgres/seed_test_data.sql
-- (also loaded on fresh Docker via 03-dataSchema.sql and 04-seed_test_data.sql).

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

SELECT current_database() AS database, now() AS imported_at;
