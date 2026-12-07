package com.fairyland.academic.repo;

import com.fairyland.academic.domain.Enrollment;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EnrollmentRepository extends JpaRepository<Enrollment, UUID> {
  boolean existsByCourseIdAndStudentId(UUID courseId, UUID studentId);

  java.util.Optional<Enrollment> findByCourseIdAndStudentId(UUID courseId, UUID studentId);

  boolean existsByPaymentId(UUID paymentId);

  List<Enrollment> findByStudentId(UUID studentId);

  List<Enrollment> findByCourseId(UUID courseId);

  List<Enrollment> findByStatus(String status);

  long countByCourseId(UUID courseId);
}
