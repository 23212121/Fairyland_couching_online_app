package com.fairyland.academic.repo;

import com.fairyland.academic.domain.MenuRight;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MenuRightRepository extends JpaRepository<MenuRight, UUID> {
  List<MenuRight> findAllByOrderBySortOrderAsc();

  Optional<MenuRight> findByMenuKey(String menuKey);
}
