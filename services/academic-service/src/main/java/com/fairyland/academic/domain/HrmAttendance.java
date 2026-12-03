package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "hrm_attendance", uniqueConstraints = @UniqueConstraint(columnNames = {"person_id", "day"}))
public class HrmAttendance {
  @Id
  private UUID id;

  @Column(nullable = false)
  private UUID personId;

  @Column(nullable = false)
  private LocalDate day;

  private LocalTime inTime;
  private LocalTime outTime;

  @Column(nullable = false, length = 20)
  private String status;

  private Double checkInLatitude;
  private Double checkInLongitude;
  private Integer serverDistanceMeters;
  private Boolean locationVerified;
  private Double checkOutLatitude;
  private Double checkOutLongitude;
  private Integer checkOutDistanceMeters;
  private Boolean checkOutLocationVerified;
  private Boolean wifiVerified;
  private String reportedWifiSsid;
  private String verificationNote;

  @PrePersist
  void prePersist() {
    if (id == null) id = UUID.randomUUID();
    if (status == null) status = "Present";
  }
}
