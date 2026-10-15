package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.DownloadLog;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface DownloadLogRepository extends JpaRepository<DownloadLog, UUID> {
  List<DownloadLog> findByUserIdOrderByDownloadedAtDesc(UUID userId);
}
