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
@Table(name = "school_calendar_events")
public class SchoolCalendarEvent {
  @Id
  private UUID id;

  @Column(nullable = false, length = 200)
  private String title;

  @Column(nullable = false)
  private LocalDate eventDate;

  @Column(nullable = false, length = 32)
  private String eventType = "EVENT";

  @Column(nullable = false, length = 32)
  private String audience = "ALL";

  @Column(length = 2000)
  private String description;

  @Column(nullable = false)
  private UUID createdBy;

  @Column(nullable = false)
  private Instant createdAt;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (createdAt == null) createdAt = Instant.now();
  }
}
