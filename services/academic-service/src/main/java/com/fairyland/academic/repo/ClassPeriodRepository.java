package com.fairyland.academic.repo;

import com.fairyland.academic.domain.ClassPeriod;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ClassPeriodRepository extends JpaRepository<ClassPeriod, UUID> {
  List<ClassPeriod> findByTeacherIdOrderByStartTimeAsc(UUID teacherId);
}
