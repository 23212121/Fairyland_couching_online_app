package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmHoliday;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmHolidayRepository extends JpaRepository<HrmHoliday, UUID> {
  List<HrmHoliday> findAllByOrderByHolidayDateAsc();
}
