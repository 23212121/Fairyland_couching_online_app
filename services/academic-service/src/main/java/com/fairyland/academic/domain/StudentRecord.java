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
@Table(name = "students")
public class StudentRecord {
  @Id
  private UUID id;

  @Column(nullable = false, unique = true, length = 20)
  private String studentCode;

  @Column(nullable = false, unique = true)
  private UUID userId;

  @Column(nullable = false, unique = true, length = 40)
  private String username;

  @Column(nullable = false, length = 160)
  private String fullName;

  @Column(nullable = false)
  private LocalDate dateOfBirth;

  @Column(length = 20)
  private String gender;

  @Column(length = 160)
  private String email;

  @Column(nullable = false, length = 30)
  private String phone;

  @Column(length = 30)
  private String alternatePhone;

  @Column(length = 1000)
  private String address;

  @Column(name = "state_name", length = 80)
  private String stateName;

  @Column(length = 80)
  private String city;

  @Column(length = 10)
  private String pinCode;

  @Column(name = "map_location_link", length = 1000)
  private String mapLocationLink;

  private Double latitude;

  private Double longitude;

  @Column(length = 300)
  private String photoKey;

  @Column(length = 80)
  private String photoContentType;

  @Column(nullable = false, length = 20)
  private String accountStatus;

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
  }
}
