package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolExtraClassStudent;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolExtraClassStudentRepository extends JpaRepository<SchoolExtraClassStudent, UUID> {
  List<SchoolExtraClassStudent> findByExtraClassId(UUID extraClassId);

  void deleteByExtraClassId(UUID extraClassId);
}
