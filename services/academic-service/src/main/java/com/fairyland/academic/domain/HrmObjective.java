package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "hrm_objectives")
public class HrmObjective {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false, length = 120)
  private String ownerName;

  @Column(nullable = false, length = 500)
  private String title;

  @Column(nullable = false, length = 40)
  private String objectiveType;

  @Column(nullable = false, length = 20)
  private String timeframe;

  @Column(nullable = false, length = 40)
  private String status;

  @Column(nullable = false)
  private int weightPercent;

  @Column(nullable = false, length = 20)
  private String visibility;

  @Column(nullable = false)
  private LocalDate dueDate;

  @Column(nullable = false)
  private int progressPercent;

  @Column(nullable = false)
  private int targetPercent;

  @Column(length = 300)
  private String tags;

  @Column(length = 4000)
  private String keyResults;

  @Column(length = 4000)
  private String initiatives;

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
    if (targetPercent <= 0) {
      targetPercent = 100;
    }
  }
}
