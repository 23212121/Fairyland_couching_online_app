package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolSubjectMaster;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolSubjectMasterRepository extends JpaRepository<SchoolSubjectMaster, UUID> {
  Optional<SchoolSubjectMaster> findByCodeIgnoreCase(String code);

  Optional<SchoolSubjectMaster> findByNameIgnoreCase(String name);
}
