package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmAnnouncement;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmAnnouncementRepository extends JpaRepository<HrmAnnouncement, UUID> {
  List<HrmAnnouncement> findTop30ByOrderByCreatedAtDesc();
}
