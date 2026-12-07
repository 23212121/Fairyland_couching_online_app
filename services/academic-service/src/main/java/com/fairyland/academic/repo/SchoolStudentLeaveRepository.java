package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolStudentLeave;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolStudentLeaveRepository extends JpaRepository<SchoolStudentLeave, UUID> {
  List<SchoolStudentLeave> findByStudentUserIdOrderByFromDateDesc(UUID studentUserId);
}
