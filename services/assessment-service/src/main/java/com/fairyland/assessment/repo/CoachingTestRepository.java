package com.fairyland.assessment.repo;

import com.fairyland.assessment.domain.CoachingTest;
import com.fairyland.assessment.domain.TestStatus;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CoachingTestRepository extends JpaRepository<CoachingTest, UUID> {
  List<CoachingTest> findByCreatedByOrderByCreatedAtDesc(UUID createdBy);

  List<CoachingTest> findAllByOrderByCreatedAtDesc();

  List<CoachingTest> findByStatusInOrderByStartAtAsc(Collection<TestStatus> statuses);
}
