package com.fairyland.academic.repo;

import com.fairyland.academic.domain.CatalogSubject;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CatalogSubjectRepository extends JpaRepository<CatalogSubject, UUID> {
  List<CatalogSubject> findAllByOrderBySortOrderAscTitleAsc();

  boolean existsByTitleIgnoreCase(String title);
}
