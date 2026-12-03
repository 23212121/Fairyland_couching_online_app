package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.LiveClassAttendance;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LiveClassAttendanceRepository extends JpaRepository<LiveClassAttendance, UUID> {
  List<LiveClassAttendance> findByLiveClassIdOrderByJoinedAtAsc(UUID liveClassId);

  Optional<LiveClassAttendance> findFirstByLiveClassIdAndStudentUserIdAndLeftAtIsNullOrderByJoinedAtDesc(
      UUID liveClassId, UUID studentUserId);

  List<LiveClassAttendance> findByLiveClassIdAndStudentUserIdOrderByJoinedAtAsc(UUID liveClassId, UUID studentUserId);
}
