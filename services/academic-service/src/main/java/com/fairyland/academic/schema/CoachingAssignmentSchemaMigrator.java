package com.fairyland.academic.schema;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class CoachingAssignmentSchemaMigrator implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(CoachingAssignmentSchemaMigrator.class);
  private final JdbcTemplate jdbc;

  public CoachingAssignmentSchemaMigrator(JdbcTemplate jdbc) {
    this.jdbc = jdbc;
  }

  @Override
  public void run(ApplicationArguments args) {
    jdbc.execute(
        """
        CREATE TABLE IF NOT EXISTS coaching_assignments (
          id uuid PRIMARY KEY,
          title varchar(200) NOT NULL,
          instructions varchar(4000),
          class_id uuid,
          section_id uuid,
          subject_id uuid,
          course_id uuid,
          catalog_subject_id uuid,
          teacher_id uuid NOT NULL,
          max_marks integer NOT NULL DEFAULT 50,
          pass_marks integer NOT NULL DEFAULT 20,
          due_at timestamptz,
          status varchar(16) NOT NULL DEFAULT 'PUBLISHED',
          created_by uuid NOT NULL,
          created_at timestamptz NOT NULL,
          updated_at timestamptz NOT NULL
        )
        """);
    jdbc.execute(
        """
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
          CONSTRAINT coaching_assignment_submissions_uk UNIQUE (assignment_id, student_user_id)
        )
        """);
    jdbc.execute("ALTER TABLE coaching_assignments ADD COLUMN IF NOT EXISTS course_id uuid");
    jdbc.execute("ALTER TABLE coaching_assignments ADD COLUMN IF NOT EXISTS catalog_subject_id uuid");
    jdbc.execute("ALTER TABLE coaching_assignments ALTER COLUMN class_id DROP NOT NULL");
    jdbc.execute(
        "CREATE INDEX IF NOT EXISTS coaching_assignments_section_idx ON coaching_assignments (section_id, status)");
    jdbc.execute(
        "CREATE INDEX IF NOT EXISTS coaching_assignments_course_idx ON coaching_assignments (course_id, status)");
    jdbc.execute(
        "CREATE INDEX IF NOT EXISTS coaching_assignments_teacher_idx ON coaching_assignments (teacher_id, created_at DESC)");
    jdbc.execute(
        "CREATE INDEX IF NOT EXISTS coaching_assignment_submissions_student_idx ON coaching_assignment_submissions (student_user_id, status)");
    jdbc.execute(
        """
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
        )
        """);
    jdbc.execute(
        """
        CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_question_uk
          ON coaching_assignment_attachments (assignment_id)
          WHERE kind = 'QUESTION'
        """);
    jdbc.execute(
        """
        CREATE UNIQUE INDEX IF NOT EXISTS coaching_assignment_attachments_answer_uk
          ON coaching_assignment_attachments (submission_id)
          WHERE kind = 'ANSWER'
        """);
    log.info("coaching assignment tables are ready");
  }
}
