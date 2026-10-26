package com.fairyland.academic.repo;

import com.fairyland.academic.domain.MenuFile;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MenuFileRepository extends JpaRepository<MenuFile, UUID> {
  List<MenuFile> findByMenuIdOrderByCreatedAtDesc(UUID menuId);

  long countByMenuId(UUID menuId);

  boolean existsByMenuId(UUID menuId);

  List<MenuFile> findByKindOrderByCreatedAtDesc(String kind);
}
