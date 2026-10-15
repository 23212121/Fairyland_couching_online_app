package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmPost;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmPostRepository extends JpaRepository<HrmPost, UUID> {
  List<HrmPost> findTop30ByOrderByCreatedAtDesc();
}
