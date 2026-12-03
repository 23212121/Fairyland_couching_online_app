package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmAttendanceCorrection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmAttendanceCorrectionRepository extends JpaRepository<HrmAttendanceCorrection, UUID> {
  List<HrmAttendanceCorrection> findByPersonIdOrderByCreatedAtDesc(UUID personId);

  List<HrmAttendanceCorrection> findAllByOrderByCreatedAtDesc();
}
