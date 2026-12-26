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
public class VideoUploadSchemaMigrator implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(VideoUploadSchemaMigrator.class);
  private final JdbcTemplate jdbc;

  public VideoUploadSchemaMigrator(JdbcTemplate jdbc) {
    this.jdbc = jdbc;
  }

  @Override
  public void run(ApplicationArguments args) {
    jdbc.execute("ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS upload_target varchar(24) NOT NULL DEFAULT 'MENU'");
    jdbc.execute("ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS content_library_id uuid");
    jdbc.execute("ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_subject_id uuid");
    jdbc.execute("ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_lesson_id uuid");
    jdbc.execute("ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_preview boolean NOT NULL DEFAULT false");
    jdbc.execute("ALTER TABLE video_upload_sessions ADD COLUMN IF NOT EXISTS catalog_publish boolean NOT NULL DEFAULT true");
    jdbc.execute("ALTER TABLE video_upload_sessions ALTER COLUMN menu_id DROP NOT NULL");
    log.info("video_upload_sessions is ready for catalog and library uploads");
  }
}
