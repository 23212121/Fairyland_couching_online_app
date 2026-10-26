package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmObjective;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmObjectiveRepository extends JpaRepository<HrmObjective, UUID> {
  List<HrmObjective> findByPersonIdOrderByTimeframeDescDueDateAsc(UUID personId);
}
