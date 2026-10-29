package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmLeaveDay;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.transaction.annotation.Transactional;

public interface HrmLeaveDayRepository extends JpaRepository<HrmLeaveDay, UUID> {
  List<HrmLeaveDay> findByRequestIdOrderByDayAsc(UUID requestId);

  List<HrmLeaveDay> findByPersonIdAndDayStatus(UUID personId, String dayStatus);

  @Modifying(clearAutomatically = true, flushAutomatically = true)
  @Transactional
  void deleteByRequestId(UUID requestId);
}
