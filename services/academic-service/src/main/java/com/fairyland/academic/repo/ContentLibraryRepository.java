package com.fairyland.academic.repo;

import com.fairyland.academic.domain.ContentLibraryItem;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ContentLibraryRepository extends JpaRepository<ContentLibraryItem, UUID> {
  List<ContentLibraryItem> findByStatusOrderByCreatedAtDesc(String status);
}