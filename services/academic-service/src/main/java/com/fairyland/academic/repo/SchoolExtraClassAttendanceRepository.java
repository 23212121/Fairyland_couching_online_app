package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolExtraClassAttendance;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolExtraClassAttendanceRepository extends JpaRepository<SchoolExtraClassAttendance, UUID> {
  List<SchoolExtraClassAttendance> findByExtraClassId(UUID extraClassId);

  Optional<SchoolExtraClassAttendance> findByExtraClassIdAndStudentUserId(UUID extraClassId, UUID studentUserId);
}
