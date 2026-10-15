package com.fairyland.assessment.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "test_questions")
public class TestQuestion {
  @Id
  private UUID id;

  @ManyToOne(fetch = FetchType.LAZY)
  @JoinColumn(name = "test_id", nullable = false)
  private CoachingTest test;

  @Column(nullable = false, length = 4000)
  private String questionText;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 40)
  private AnswerType answerType;

  @Column(nullable = false, precision = 8, scale = 2)
  private BigDecimal marks;

  @Column(nullable = false)
  private int questionOrder;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 40)
  private EvaluationMode evaluationMode;

  @Column(length = 4000)
  private String modelAnswer;

  @OneToMany(mappedBy = "question", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
  @OrderBy("optionOrder")
  private List<QuestionOption> options = new ArrayList<>();

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
