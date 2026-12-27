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
@Table(name = "subjects")
public class Subject {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID courseId;

  @Column(nullable = false)
  private String title;

  @Column(length = 80)
  private String code;

  @Column(length = 2000)
  private String description;

  @Column(nullable = false)
  private int sortOrder;

  @Column(length = 1000)
  private String imageUrl;

  @Column(nullable = false, columnDefinition = "boolean default true")
  private boolean active = true;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
