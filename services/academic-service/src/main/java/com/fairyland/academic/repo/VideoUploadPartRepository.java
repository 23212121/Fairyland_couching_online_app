package com.fairyland.academic.repo;

import com.fairyland.academic.domain.VideoUploadPart;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VideoUploadPartRepository extends JpaRepository<VideoUploadPart, UUID> {
  List<VideoUploadPart> findBySessionIdOrderByPartNumberAsc(UUID sessionId);

  void deleteBySessionId(UUID sessionId);
}