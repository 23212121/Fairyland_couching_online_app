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
@Table(name = "hrm_leave_policies")
public class HrmLeavePolicy {
  @Id
  private UUID id;

  @Column(nullable = false, unique = true, length = 40)
  private String name;

  @Column(nullable = false)
  private int days;

  @Column(nullable = false)
  private int sortOrder;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
  }
}
