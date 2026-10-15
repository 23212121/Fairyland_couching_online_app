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
@Table(name = "menu_rights")
public class MenuRight {
  @Id
  private UUID id;

  @Column(nullable = false, unique = true, length = 80)
  private String menuKey;

  @Column(nullable = false, length = 120)
  private String menuName;

  @Column(nullable = false)
  private int assigned;

  @Column(nullable = false)
  private int sortOrder;

  @PrePersist
  void prePersist() {
    if (id == null) {
      id = UUID.randomUUID();
    }
  }
}
