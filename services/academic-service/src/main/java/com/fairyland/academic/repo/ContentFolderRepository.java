package com.fairyland.academic.repo;

import com.fairyland.academic.domain.ContentFolder;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ContentFolderRepository extends JpaRepository<ContentFolder, UUID> {
  List<ContentFolder> findBySubjectIdAndParentIdIsNullOrderByNameAsc(UUID subjectId);

  List<ContentFolder> findBySubjectIdAndParentIdOrderByNameAsc(UUID subjectId, UUID parentId);

  Optional<ContentFolder> findBySubjectIdAndParentIdIsNullAndNameIgnoreCase(UUID subjectId, String name);

  Optional<ContentFolder> findBySubjectIdAndParentIdAndNameIgnoreCase(UUID subjectId, UUID parentId, String name);

  boolean existsByParentId(UUID parentId);
}
