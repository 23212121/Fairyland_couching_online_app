package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmLeavePolicy;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmLeavePolicyRepository extends JpaRepository<HrmLeavePolicy, UUID> {
  Optional<HrmLeavePolicy> findByNameIgnoreCase(String name);

  List<HrmLeavePolicy> findAllByOrderBySortOrderAscNameAsc();
}
