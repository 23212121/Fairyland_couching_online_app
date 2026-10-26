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
@Table(name = "teacher_onboarding")
public class TeacherOnboarding {
  @Id
  private UUID id;

  @Column(unique = true, length = 24)
  private String teacherCode;

  @Column(nullable = false, length = 160)
  private String fullName;

  @Column(nullable = false, length = 30)
  private String phone;

  @Column(nullable = false, length = 160)
  private String qualification;

  @Column(nullable = false, length = 160)
  private String highestQualification;

  @Column(nullable = false)
  private LocalDate joiningDate;

  private LocalDate endDate;

  @Column(nullable = false, length = 20)
  private String contractType;

  /** Linked FAIRYLAND login (TEACHER role) for chat and portal access. */
  private UUID userId;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
