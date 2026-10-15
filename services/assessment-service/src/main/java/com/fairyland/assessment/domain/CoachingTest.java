package com.fairyland.assessment.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "tests")
public class CoachingTest {
  @Id
  private UUID id;

  @Column(nullable = false)
  private String name;

  @Column(length = 4000)
  private String description;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private UUID subjectId;

  private UUID menuId;

  @Column(length = 1000)
  private String className;

  @Column(nullable = false)
  private UUID teacherId;

  @Column(nullable = false, precision = 8, scale = 2)
  private BigDecimal totalMarks;

  @Column(nullable = false)
  private int totalQuestions;

  @Column(precision = 8, scale = 2)
  private BigDecimal passingMarks;

  @Column(precision = 5, scale = 2)
  private BigDecimal passingPercent;

  @Column(nullable = false)
  private int durationMinutes;

  @Column(nullable = false)
  private boolean negativeMarking;

  @Column(nullable = false, precision = 8, scale = 2)
  private BigDecimal negativeMarks;

  @Column(nullable = false)
  private int maxAttempts;

  @Column(nullable = false)
  private boolean shuffleQuestions;

  @Column(nullable = false)
  private boolean shuffleAnswers;

  @Column(nullable = false)
  private boolean showCorrectAnswers;

  @Column(nullable = false)
  private Instant startAt;

  @Column(nullable = false)
  private Instant endAt;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 40)
  private TestStatus status;

  @Column(nullable = false)
  private UUID createdBy;

  @Column(nullable = false)
  private Instant createdAt;

  @Column(nullable = false)
  private Instant updatedAt;

  @OneToMany(mappedBy = "test", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
  @OrderBy("questionOrder")
  private List<TestQuestion> questions = new ArrayList<>();

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
    Instant now = Instant.now();
    if (createdAt == null) {
      createdAt = now;
    }
    if (updatedAt == null) {
      updatedAt = now;
    }
  }
}
