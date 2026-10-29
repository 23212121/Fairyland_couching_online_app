package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmLeaveRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmLeaveRepository extends JpaRepository<HrmLeaveRequest, UUID> {
  List<HrmLeaveRequest> findByPersonIdOrderByCreatedAtDesc(UUID personId);

  List<HrmLeaveRequest> findByStatusOrderByCreatedAtDesc(String status);

  List<HrmLeaveRequest> findAllByOrderByCreatedAtDesc();

  boolean existsByPublicCode(String publicCode);
}
