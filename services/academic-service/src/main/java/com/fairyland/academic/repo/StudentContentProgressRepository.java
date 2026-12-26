package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentContentProgress;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentContentProgressRepository extends JpaRepository<StudentContentProgress, UUID> {
  Optional<StudentContentProgress> findByContentLibraryIdAndStudentId(UUID contentLibraryId, UUID studentId);

  List<StudentContentProgress> findByStudentIdAndContentLibraryIdIn(UUID studentId, List<UUID> contentLibraryIds);
}