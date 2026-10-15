package com.fairyland.communication.repo;

import com.fairyland.communication.domain.ChatMessage;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ChatMessageRepository extends JpaRepository<ChatMessage, UUID> {
  List<ChatMessage> findTop100ByCourseIdOrderBySentAtDesc(UUID courseId);
}
