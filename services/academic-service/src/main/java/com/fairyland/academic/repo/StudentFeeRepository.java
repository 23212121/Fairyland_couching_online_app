package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentFee;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentFeeRepository extends JpaRepository<StudentFee, UUID> {
  List<StudentFee> findByStudentIdOrderByMonthDesc(UUID studentId);

  Optional<StudentFee> findByStudentIdAndMonth(UUID studentId, String month);
}
