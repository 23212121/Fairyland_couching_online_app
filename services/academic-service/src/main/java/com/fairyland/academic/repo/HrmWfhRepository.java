package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmWfhRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmWfhRepository extends JpaRepository<HrmWfhRequest, UUID> {
  List<HrmWfhRequest> findByPersonIdOrderByCreatedAtDesc(UUID personId);

  List<HrmWfhRequest> findByStatusOrderByCreatedAtDesc(String status);
}
