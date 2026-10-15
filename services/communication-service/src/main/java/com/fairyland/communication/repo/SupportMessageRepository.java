package com.fairyland.communication.repo;

import com.fairyland.communication.domain.SupportMessage;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SupportMessageRepository extends JpaRepository<SupportMessage, UUID> {
  List<SupportMessage> findTop200ByOwnerIdOrderBySentAtDesc(UUID ownerId);

  List<SupportMessage> findTop200ByOwnerIdAndPeerIdOrderBySentAtDesc(UUID ownerId, UUID peerId);

  List<SupportMessage> findTop200ByOwnerIdAndPeerIdIsNullOrderBySentAtDesc(UUID ownerId);

  List<SupportMessage> findTop400ByOwnerIdOrderBySentAtDesc(UUID ownerId);

  List<SupportMessage> findTop400ByPeerIdOrderBySentAtDesc(UUID peerId);

  List<SupportMessage> findTop400ByOrderBySentAtDesc();
}
