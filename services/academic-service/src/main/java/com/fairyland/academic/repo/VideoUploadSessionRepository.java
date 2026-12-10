package com.fairyland.academic.repo;

import com.fairyland.academic.domain.VideoUploadSession;
import com.fairyland.academic.domain.VideoUploadSessionStatus;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VideoUploadSessionRepository extends JpaRepository<VideoUploadSession, UUID> {
  Optional<VideoUploadSession> findByIdAndTeacherId(UUID id, UUID teacherId);

  List<VideoUploadSession> findByTeacherIdAndStatusInOrderByUpdatedAtDesc(
      UUID teacherId, List<VideoUploadSessionStatus> statuses);
}