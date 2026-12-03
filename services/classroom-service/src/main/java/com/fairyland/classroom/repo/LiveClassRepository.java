package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.LiveClass;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LiveClassRepository extends JpaRepository<LiveClass, UUID> {
  List<LiveClass> findBySubjectIdOrderByStartAtAsc(UUID subjectId);

  List<LiveClass> findByTeacherIdOrderByStartAtDesc(UUID teacherId);

  List<LiveClass> findAllByOrderByStartAtDesc();

  List<LiveClass> findByReminderSentFalseAndStartAtBetween(Instant from, Instant to);
}
