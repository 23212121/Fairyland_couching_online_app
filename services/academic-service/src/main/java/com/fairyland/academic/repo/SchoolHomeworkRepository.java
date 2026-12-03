package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolHomework;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolHomeworkRepository extends JpaRepository<SchoolHomework, UUID> {
  List<SchoolHomework> findByTeacherIdOrderByDueAtAsc(UUID teacherId);

  List<SchoolHomework> findByClassIdOrderByDueAtAsc(UUID classId);

  List<SchoolHomework> findBySectionIdOrderByDueAtAsc(UUID sectionId);

  List<SchoolHomework> findByClassIdInOrderByDueAtAsc(Collection<UUID> classIds);

  List<SchoolHomework> findAllByOrderByDueAtAsc();
}
