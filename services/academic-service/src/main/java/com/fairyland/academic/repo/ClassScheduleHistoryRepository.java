package com.fairyland.academic.repo;

import com.fairyland.academic.domain.ClassScheduleHistory;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ClassScheduleHistoryRepository extends JpaRepository<ClassScheduleHistory, UUID> {
  List<ClassScheduleHistory> findTop100ByPeriodIdOrderByChangedAtDesc(UUID periodId);

  List<ClassScheduleHistory> findTop100ByTeacherIdOrderByChangedAtDesc(UUID teacherId);
}
