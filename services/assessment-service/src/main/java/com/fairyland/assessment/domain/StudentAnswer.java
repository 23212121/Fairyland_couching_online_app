package com.fairyland.assessment.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "student_answers")
public class StudentAnswer {
  @Id
  private UUID id;

  @ManyToOne(fetch = FetchType.LAZY)
  @JoinColumn(name = "student_test_id", nullable = false)
  private StudentTest studentTest;

  @Column(nullable = false)
  private UUID questionId;

  @Column(length = 4000)
  private String selectedAnswer;

  @Column(precision = 8, scale = 2)
  private BigDecimal obtainedMarks;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 40)
  private AnswerEvaluation evaluationStatus;

  @Column(length = 2000)
  private String teacherComment;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
