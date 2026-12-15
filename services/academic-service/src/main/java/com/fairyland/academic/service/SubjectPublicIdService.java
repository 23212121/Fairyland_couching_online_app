package com.fairyland.academic.service;

import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import java.util.UUID;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SubjectPublicIdService {
  private final JdbcTemplate jdbc;
  private final SchoolGradeSubjectRepository subjects;

  public SubjectPublicIdService(JdbcTemplate jdbc, SchoolGradeSubjectRepository subjects) {
    this.jdbc = jdbc;
    this.subjects = subjects;
  }

  @EventListener(ApplicationReadyEvent.class)
  @Transactional
  public void backfillMissingIdentities() {
    jdbc.update("UPDATE school_grade_subjects SET duration_minutes = 40 WHERE duration_minutes IS NULL");
    jdbc.update("UPDATE school_grade_subjects SET weekly_periods = 5 WHERE weekly_periods IS NULL");
    jdbc.update("UPDATE school_grade_subjects SET max_marks = 100 WHERE max_marks IS NULL");
    jdbc.update("UPDATE school_grade_subjects SET pass_marks = 33 WHERE pass_marks IS NULL");
    jdbc.update("UPDATE school_grade_subjects SET subject_type = 'REGULAR' WHERE subject_type IS NULL");
    for (SchoolGradeSubject row : subjects.findAll()) {
      if (row.getPublicId() == null || row.getPublicId().isBlank()) {
        ensureIdentity(row, null);
        subjects.save(row);
      }
    }
  }

  /** Assigns a stable public id (SUB-000001) and subject code when missing. */
  public void ensureIdentity(SchoolGradeSubject row, String preferredCode) {
    if (row.getPublicId() == null || row.getPublicId().isBlank()) {
      row.setPublicId(nextPublicId());
    }
    if (row.getSubjectCode() == null || row.getSubjectCode().isBlank()) {
      String code = preferredCode != null && !preferredCode.isBlank()
          ? preferredCode.trim().toUpperCase()
          : acronymFromName(row.getSubjectName());
      row.setSubjectCode(ensureUniqueCode(code, row.getId()));
    }
  }

  private String nextPublicId() {
    Long seq = jdbc.queryForObject("SELECT nextval('school_grade_subject_public_id_seq')", Long.class);
    if (seq == null) {
      seq = 1L;
    }
    return "SUB-" + String.format("%06d", seq);
  }

  private String ensureUniqueCode(String base, UUID excludeId) {
    String candidate = base == null || base.isBlank() ? "SUBJ" : base;
    if (candidate.length() > 32) {
      candidate = candidate.substring(0, 32);
    }
    if (!codeTaken(candidate, excludeId)) {
      return candidate;
    }
    for (int i = 2; i < 1000; i++) {
      String suffix = "-" + i;
      String trimmed = candidate.length() + suffix.length() > 32
          ? candidate.substring(0, 32 - suffix.length()) + suffix
          : candidate + suffix;
      if (!codeTaken(trimmed, excludeId)) {
        return trimmed;
      }
    }
    return candidate.substring(0, Math.min(24, candidate.length())) + "-" + UUID.randomUUID().toString().substring(0, 4).toUpperCase();
  }

  private boolean codeTaken(String code, UUID excludeId) {
    return subjects.findBySubjectCodeIgnoreCase(code).stream()
        .anyMatch(row -> excludeId == null || !excludeId.equals(row.getId()));
  }

  private static String acronymFromName(String name) {
    if (name == null || name.isBlank()) {
      return "SUBJ";
    }
    String compact = name.replaceAll("[^A-Za-z]", "").toUpperCase();
    if (compact.length() <= 4) {
      return compact.isEmpty() ? "SUBJ" : compact;
    }
    return compact.substring(0, 4);
  }
}