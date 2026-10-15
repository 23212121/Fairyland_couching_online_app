package com.fairyland.communication.repo;

import com.fairyland.communication.domain.AppNotification;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NotificationRepository extends JpaRepository<AppNotification, UUID> {
  List<AppNotification> findTop100ByUserIdOrderByCreatedAtDesc(UUID userId);

  boolean existsByUserIdAndTypeAndReferenceId(UUID userId, String type, String referenceId);
}
