package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmLeaveBalanceTx;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmLeaveBalanceTxRepository extends JpaRepository<HrmLeaveBalanceTx, UUID> {
  List<HrmLeaveBalanceTx> findByPersonIdAndLeaveTypeAndYear(UUID personId, String leaveType, int year);
}
