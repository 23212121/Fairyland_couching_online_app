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

SELECT current_database() AS database, now() AS imported_at;
