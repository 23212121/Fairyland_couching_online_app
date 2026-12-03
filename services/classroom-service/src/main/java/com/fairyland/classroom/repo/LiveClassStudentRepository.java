package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.LiveClassStudent;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LiveClassStudentRepository extends JpaRepository<LiveClassStudent, UUID> {
  List<LiveClassStudent> findByLiveClassId(UUID liveClassId);

  Optional<LiveClassStudent> findByLiveClassIdAndStudentUserId(UUID liveClassId, UUID studentUserId);

  List<LiveClassStudent> findByStudentUserId(UUID studentUserId);

  long countByLiveClassId(UUID liveClassId);
}
