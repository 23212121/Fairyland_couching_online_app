package com.fairyland.assessment.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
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
@Table(name = "student_tests")
public class StudentTest {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID testId;

  @Column(nullable = false)
  private UUID studentId;

  @Column(nullable = false)
  private String studentName;

  @Column(nullable = false)
  private int attemptNumber;

  @Column(nullable = false)
  private Instant startedAt;

  @Column(nullable = false)
  private Instant expiresAt;

  private Instant submittedAt;

  @Column(nullable = false, precision = 8, scale = 2)
  private BigDecimal totalMarks;

  @Column(precision = 8, scale = 2)
  private BigDecimal obtainedMarks;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 40)
  private AttemptStatus status;

  @OneToMany(mappedBy = "studentTest", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
  private List<StudentAnswer> answers = new ArrayList<>();

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
