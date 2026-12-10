package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "course_lessons")
public class CourseLesson {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  private UUID chapterId;

  @Column(nullable = false, length = 255)
  private String title;

  @Column(length = 4000)
  private String description;

  @Column(nullable = false, length = 24)
  private String sourceType;

  @Column(length = 700)
  private String objectKey;

  @Column(length = 1000)
  private String externalUrl;

  @Column(length = 1000)
  private String thumbnailUrl;

  private Integer durationSeconds;

  @Column(nullable = false)
  private int sequenceNo;

  @Column(nullable = false)
  private boolean preview;

  @Column(nullable = false, length = 24)
  private String status;

  private Instant publishAt;

  @Column(nullable = false)
  private UUID createdBy;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    if (createdAt == null) {
      createdAt = Instant.now();
    }
    if (status == null) {
      status = "DRAFT";
    }
    if (sourceType == null) {
      sourceType = "LINK";
    }
  }
}
