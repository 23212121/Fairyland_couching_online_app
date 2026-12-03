package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.LiveClassMessage;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LiveClassMessageRepository extends JpaRepository<LiveClassMessage, UUID> {
  List<LiveClassMessage> findByLiveClassIdOrderByCreatedAtAsc(UUID liveClassId);

  List<LiveClassMessage> findByLiveClassIdAndStudentUserIdOrderByCreatedAtAsc(UUID liveClassId, UUID studentUserId);

  List<LiveClassMessage> findByLiveClassIdAndAnsweredFalseAndSenderTypeOrderByCreatedAtAsc(UUID liveClassId, String senderType);
}
