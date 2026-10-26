package com.fairyland.academic.repo;

import com.fairyland.academic.domain.AppMenu;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AppMenuRepository extends JpaRepository<AppMenu, UUID> {
  List<AppMenu> findByParentIdIsNullOrderBySortOrderAscNameAsc();

  List<AppMenu> findByParentIdIsNullAndClassNameOrderBySortOrderAscNameAsc(String className);

  List<AppMenu> findByParentIdOrderBySortOrderAscNameAsc(UUID parentId);

  Optional<AppMenu> findByParentIdIsNullAndNameIgnoreCase(String name);

  Optional<AppMenu> findByParentIdAndNameIgnoreCase(UUID parentId, String name);

  long countByParentId(UUID parentId);

  boolean existsByParentId(UUID parentId);
}
