package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentAdmission;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentAdmissionRepository extends JpaRepository<StudentAdmission, UUID> {
  List<StudentAdmission> findAllByOrderByAdmissionDateDesc();
}
