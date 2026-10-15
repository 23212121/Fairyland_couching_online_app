package com.fairyland.academic.repo;

import com.fairyland.academic.domain.AdmissionSms;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AdmissionSmsRepository extends JpaRepository<AdmissionSms, UUID> {
  Optional<AdmissionSms> findFirstByStudentIdOrderByCreatedAtDesc(UUID studentId);
}
