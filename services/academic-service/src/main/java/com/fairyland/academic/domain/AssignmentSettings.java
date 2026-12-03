package com.fairyland.academic.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "assignment_settings")
public class AssignmentSettings {
  public static final UUID SINGLETON_ID = UUID.fromString("a1111111-1111-4111-8111-111111111111");

  @Id
  private UUID id = SINGLETON_ID;

  @Column(name = "allow_self_assign", nullable = false)
  private boolean allowSelfAssign = true;

  @Column(name = "require_admin_approval", nullable = false)
  private boolean requireAdminApproval = true;

  @Column(name = "max_classes_per_teacher", nullable = false)
  private int maxClassesPerTeacher = 8;

  @Column(name = "max_hours_per_day", nullable = false)
  private int maxHoursPerDay = 6;
}
