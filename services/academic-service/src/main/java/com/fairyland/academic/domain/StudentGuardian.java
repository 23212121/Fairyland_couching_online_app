package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "student_guardians")
public class StudentGuardian {
  @Id
  private UUID id;

  @Column(nullable = false, unique = true)
  private UUID studentId;

  @Column(nullable = false, length = 160)
  private String fullName;

  @Column(nullable = false, length = 30)
  private String phone;

  @Column(length = 160)
  private String email;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
