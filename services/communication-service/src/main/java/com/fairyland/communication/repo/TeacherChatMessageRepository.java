package com.fairyland.communication.repo;

import com.fairyland.communication.domain.TeacherChatMessage;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TeacherChatMessageRepository extends JpaRepository<TeacherChatMessage, UUID> {
  List<TeacherChatMessage> findTop200ByTeacherIdAndStudentIdOrderBySentAtDesc(UUID teacherId, UUID studentId);

  List<TeacherChatMessage> findByTeacherIdAndStudentIdAndSenderIdNotAndReadAtIsNull(
      UUID teacherId, UUID studentId, UUID senderId);

  long countByTeacherIdAndStudentIdAndSenderIdAndReadAtIsNull(UUID teacherId, UUID studentId, UUID senderId);

  long countByTeacherIdAndSenderIdAndReadAtIsNull(UUID teacherId, UUID senderId);
}
