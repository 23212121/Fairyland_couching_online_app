package com.fairyland.academic.repo;

import com.fairyland.academic.domain.Course;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CourseRepository extends JpaRepository<Course, UUID> {
  List<Course> findAllByOrderByCreatedAtDesc();

  List<Course> findByPublishedTrueOrderByStartAtAsc();

  List<Course> findByIdIn(Collection<UUID> ids);

  List<Course> findByCatalogSubjectIdOrderByCreatedAtDesc(UUID catalogSubjectId);

  long countByCatalogSubjectId(UUID catalogSubjectId);
}
