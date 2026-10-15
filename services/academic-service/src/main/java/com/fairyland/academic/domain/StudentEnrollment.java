package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "student_enrollments")
public class StudentEnrollment {
  @Id
  private UUID id;

  @Column(nullable = false, unique = true)
  private UUID studentId;

  @Column(nullable = false, length = 160)
  private String institute;

  @Column(nullable = false, length = 40)
  private String className;

  @Column(length = 40)
  private String board;

  @Column(length = 160)
  private String schoolName;

  @Column(nullable = false, length = 20)
  private String academicSession;

  @Column(length = 500)
  private String subjects;

  @Column(length = 160)
  private String previousQualification;

  @Column(nullable = false, length = 160)
  private String courseName;

  @Column(length = 80)
  private String batchName;

  private UUID teacherId;

  @Column(nullable = false)
  private LocalDate admissionDate;

  private LocalDate courseStart;

  private LocalDate courseEnd;

  @Column(nullable = false, length = 20)
  private String enrollmentStatus;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
