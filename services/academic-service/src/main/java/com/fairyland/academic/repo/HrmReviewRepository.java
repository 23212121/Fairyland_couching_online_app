package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmReview;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmReviewRepository extends JpaRepository<HrmReview, UUID> {
  List<HrmReview> findByPersonIdOrderByReviewDateDesc(UUID personId);
}
