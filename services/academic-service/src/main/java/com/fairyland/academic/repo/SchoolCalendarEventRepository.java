package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SchoolCalendarEvent;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SchoolCalendarEventRepository extends JpaRepository<SchoolCalendarEvent, UUID> {
  List<SchoolCalendarEvent> findByEventDateGreaterThanEqualOrderByEventDateAsc(LocalDate from);

  List<SchoolCalendarEvent> findByEventDateBetweenOrderByEventDateAsc(LocalDate from, LocalDate to);

  List<SchoolCalendarEvent> findAllByOrderByEventDateAsc();
}
