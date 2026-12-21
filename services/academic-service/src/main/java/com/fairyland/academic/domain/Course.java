package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "courses")
public class Course {
  @Id
  private UUID id;

  @Column(nullable = false)
  private String title;

  @Column(length = 4000)
  private String description;

  @Column(nullable = false, precision = 12, scale = 2)
  private BigDecimal priceInr;

  @Column(precision = 12, scale = 2)
  private BigDecimal listPriceInr;

  @Column(nullable = false, columnDefinition = "boolean default false")
  private boolean free = false;

  @Column(nullable = false, columnDefinition = "boolean default false")
  private boolean discountEnabled = false;

  @Column(nullable = false, columnDefinition = "boolean default false")
  private boolean lifetime = false;

  private Integer validityMonths;

  private Integer validityDays;

  @Column(length = 120)
  private String className;

  @Column(length = 32)
  private String sectionName;

  @Column(length = 64)
  private String subjectCode;

  @Column(length = 1000)
  private String bannerUrl;

  @Column(length = 64)
  private String language;

  @Column(length = 4000)
  private String objectives;

  private Integer liveClassesPerWeek;

  private Integer lectureCount;

  @Column(length = 64)
  private String durationLabel;

  @Column(length = 120)
  private String teacherDisplayName;

  @Column(nullable = false, columnDefinition = "boolean default true")
  private boolean studyMaterialsIncluded = true;

  @Column(nullable = false, columnDefinition = "boolean default true")
  private boolean assignmentsIncluded = true;

  @Column(nullable = false)
  private Instant startAt;

  @Column(nullable = false)
  private Instant endAt;

  @Column(nullable = false)
  private boolean published;

  private UUID catalogSubjectId;

  /** When set, paying students are auto-enrolled into this batch (school_grade_sections). */
  private UUID catalogSectionId;

  @Column(length = 24)
  private String approvalStatus;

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
  }
}
