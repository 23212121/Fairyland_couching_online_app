package com.fairyland.academic.schema;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

@Component
@Order(1)
public class CoachingHierarchyMigrator implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(CoachingHierarchyMigrator.class);
  private final JdbcTemplate jdbc;

  public CoachingHierarchyMigrator(JdbcTemplate jdbc) {
    this.jdbc = jdbc;
  }

  @Override
  public void run(ApplicationArguments args) {
    jdbc.execute("ALTER TABLE subjects ADD COLUMN IF NOT EXISTS image_url varchar(1000)");
    jdbc.execute("ALTER TABLE subjects ADD COLUMN IF NOT EXISTS active boolean NOT NULL DEFAULT true");
    jdbc.execute("ALTER TABLE subjects ADD COLUMN IF NOT EXISTS code varchar(80)");
    jdbc.execute("ALTER TABLE course_chapters ADD COLUMN IF NOT EXISTS subject_id uuid");
    jdbc.execute("ALTER TABLE course_chapters ADD COLUMN IF NOT EXISTS active boolean NOT NULL DEFAULT true");
    jdbc.execute("ALTER TABLE coaching_assignments ADD COLUMN IF NOT EXISTS chapter_id uuid");
    jdbc.execute("ALTER TABLE live_classes ADD COLUMN IF NOT EXISTS chapter_id uuid");
    jdbc.execute(
        """
        INSERT INTO subjects (id, course_id, title, description, sort_order, active)
        SELECT gen_random_uuid(), c.id, COALESCE(cs.title, 'General'), cs.description, 0, true
        FROM courses c
        LEFT JOIN catalog_subjects cs ON cs.id = c.catalog_subject_id
        WHERE c.catalog_subject_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM subjects s WHERE s.course_id = c.id)
        """);
    jdbc.execute(
        """
        UPDATE course_chapters ch
        SET subject_id = s.id
        FROM subjects s
        WHERE ch.subject_id IS NULL
          AND s.course_id = ch.course_id
          AND s.id = (
            SELECT s2.id FROM subjects s2
            WHERE s2.course_id = ch.course_id
            ORDER BY s2.sort_order, s2.title
            LIMIT 1
          )
        """);
    jdbc.execute(
        """
        UPDATE coaching_assignments a
        SET subject_id = s.id
        FROM subjects s
        WHERE a.course_id IS NOT NULL
          AND s.course_id = a.course_id
          AND (a.subject_id IS NULL OR NOT EXISTS (SELECT 1 FROM subjects sx WHERE sx.id = a.subject_id))
          AND s.id = (
            SELECT s2.id FROM subjects s2
            WHERE s2.course_id = a.course_id
            ORDER BY s2.sort_order, s2.title
            LIMIT 1
          )
        """);
    jdbc.execute(
        """
        UPDATE live_classes lc
        SET subject_id = s.id,
            batch_id = NULL,
            section_name = s.title
        FROM subjects s
        WHERE lc.course_id IS NOT NULL
          AND s.course_id = lc.course_id
          AND (lc.subject_id IS NULL OR NOT EXISTS (SELECT 1 FROM subjects sx WHERE sx.id = lc.subject_id))
          AND s.id = (
            SELECT s2.id FROM subjects s2
            WHERE s2.course_id = lc.course_id
            ORDER BY s2.sort_order, s2.title
            LIMIT 1
          )
        """);
    jdbc.execute("UPDATE live_classes SET batch_id = NULL WHERE batch_id IS NOT NULL");
    jdbc.execute(
        """
        INSERT INTO subjects (id, course_id, title, description, sort_order, active)
        SELECT gen_random_uuid(), c.id, c.title, c.description, 0, true
        FROM courses c
        WHERE NOT EXISTS (SELECT 1 FROM subjects s WHERE s.course_id = c.id)
        """);
    jdbc.execute(
        """
        INSERT INTO course_chapters (id, course_id, subject_id, title, description, sort_order, active, created_at)
        SELECT gen_random_uuid(), s.course_id, s.id, s.title, s.description, 0, true, now()
        FROM subjects s
        WHERE NOT EXISTS (SELECT 1 FROM course_chapters ch WHERE ch.subject_id = s.id)
        """);
    log.info("coaching course, subject, and chapter hierarchy is ready");
  }
}
