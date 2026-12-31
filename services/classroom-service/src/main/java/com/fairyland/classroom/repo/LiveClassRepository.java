package com.fairyland.classroom.repo;

import com.fairyland.classroom.domain.LiveClass;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface LiveClassRepository extends JpaRepository<LiveClass, UUID> {
  List<LiveClass> findBySubjectIdOrderByStartAtAsc(UUID subjectId);

  List<LiveClass> findByTeacherIdOrderByStartAtDesc(UUID teacherId);

  List<LiveClass> findAllByOrderByStartAtDesc();

  List<LiveClass> findByReminderSentFalseAndStartAtBetween(Instant from, Instant to);

  @Query("""
      SELECT c FROM LiveClass c
      WHERE (c.status IS NULL OR UPPER(c.status) = 'SCHEDULED')
        AND c.startAt <= :now
        AND c.endAt > :now
      """)
  List<LiveClass> findDueToAutoStart(@Param("now") Instant now);

  @Query("""
      SELECT c FROM LiveClass c
      WHERE c.teacherId = :teacherId
        AND (c.status IS NULL OR UPPER(c.status) NOT IN ('CANCELLED', 'ENDED'))
        AND c.startAt < :endAt
        AND c.endAt > :startAt
        AND (:excludeId IS NULL OR c.id <> :excludeId)
      """)
  List<LiveClass> findTeacherConflicts(
      @Param("teacherId") UUID teacherId,
      @Param("startAt") Instant startAt,
      @Param("endAt") Instant endAt,
      @Param("excludeId") UUID excludeId);
}
