package com.fairyland.academic.repo;

import com.fairyland.academic.domain.Material;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MaterialRepository extends JpaRepository<Material, UUID> {
  List<Material> findBySubjectIdOrderByCreatedAtDesc(UUID subjectId);

  List<Material> findBySubjectIdAndFolderIdOrderByCreatedAtDesc(UUID subjectId, UUID folderId);

  List<Material> findBySubjectIdAndFolderIdIsNullOrderByCreatedAtDesc(UUID subjectId);

  boolean existsByFolderId(UUID folderId);

  List<Material> findByCourseIdInOrderByCreatedAtDesc(Collection<UUID> courseIds);

  long countByCourseId(UUID courseId);

  void deleteBySubjectId(UUID subjectId);

  void deleteByCourseId(UUID courseId);
}
