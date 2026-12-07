package com.fairyland.academic.repo;

import com.fairyland.academic.domain.EnrollmentAudit;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EnrollmentAuditRepository extends JpaRepository<EnrollmentAudit, UUID> {
  List<EnrollmentAudit> findByEnrollmentIdOrderByCreatedAtDesc(UUID enrollmentId);
}
