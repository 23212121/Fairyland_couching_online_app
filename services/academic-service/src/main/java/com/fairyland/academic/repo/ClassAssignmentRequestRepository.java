package com.fairyland.academic.repo;

import com.fairyland.academic.domain.ClassAssignmentRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ClassAssignmentRequestRepository extends JpaRepository<ClassAssignmentRequest, UUID> {
  List<ClassAssignmentRequest> findByStatusOrderByRequestedAtDesc(String status);

  List<ClassAssignmentRequest> findByTeacherIdOrderByRequestedAtDesc(UUID teacherId);
}
