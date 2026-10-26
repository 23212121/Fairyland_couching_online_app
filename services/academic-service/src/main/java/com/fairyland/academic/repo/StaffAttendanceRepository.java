package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StaffAttendance;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StaffAttendanceRepository extends JpaRepository<StaffAttendance, UUID> {
  List<StaffAttendance> findByPersonIdOrderByDayDesc(UUID personId);

  Optional<StaffAttendance> findByPersonIdAndDay(UUID personId, LocalDate day);

  List<StaffAttendance> findByDay(LocalDate day);

  List<StaffAttendance> findByDayGreaterThanEqual(LocalDate day);

  List<StaffAttendance> findByPersonIdInAndDayGreaterThanEqual(Collection<UUID> personIds, LocalDate day);
}
