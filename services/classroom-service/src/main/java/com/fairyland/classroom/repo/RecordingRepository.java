package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.Recording;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface RecordingRepository extends JpaRepository<Recording, UUID> {
  List<Recording> findBySubjectIdOrderByCreatedAtDesc(UUID subjectId);
}
