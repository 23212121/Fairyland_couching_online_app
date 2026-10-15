package com.fairyland.academic.repo;

import com.fairyland.academic.domain.MenuFileLog;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MenuFileLogRepository extends JpaRepository<MenuFileLog, UUID> {
  List<MenuFileLog> findTop30ByMenuIdOrderByCreatedAtDesc(UUID menuId);
}
