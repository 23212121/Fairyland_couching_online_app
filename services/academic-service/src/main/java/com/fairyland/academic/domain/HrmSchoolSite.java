package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "hrm_school_site")
public class HrmSchoolSite {
  @Id
  private UUID id;

  @Column(nullable = false, length = 160)
  private String schoolName;

  @Column(nullable = false)
  private Double latitude;

  @Column(nullable = false)
  private Double longitude;

  @Column(nullable = false)
  private Integer radiusMeters;

  @Column(nullable = false)
  private Instant updatedAt;

  @Column(length = 160)
  private String updatedBy;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (updatedAt == null) updatedAt = Instant.now();
    if (radiusMeters == null) radiusMeters = 100;
  }

  @PreUpdate
  void preUpdate() {
    updatedAt = Instant.now();
  }
}
