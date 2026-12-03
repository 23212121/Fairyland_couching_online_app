package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmAttendance;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmAttendanceRepository extends JpaRepository<HrmAttendance, UUID> {
  Optional<HrmAttendance> findByPersonIdAndDay(UUID personId, LocalDate day);

  List<HrmAttendance> findByPersonIdOrderByDayDesc(UUID personId);

  List<HrmAttendance> findByDayGreaterThanEqual(LocalDate day);

  List<HrmAttendance> findByDay(LocalDate day);

  List<HrmAttendance> findByDayBetween(LocalDate start, LocalDate end);
}
