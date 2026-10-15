package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StaffSalary;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StaffSalaryRepository extends JpaRepository<StaffSalary, UUID> {
  List<StaffSalary> findByPersonIdOrderByMonthDesc(UUID personId);

  Optional<StaffSalary> findByPersonIdAndMonth(UUID personId, String month);
}
