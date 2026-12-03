package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmSchoolSite;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmSchoolSiteRepository extends JpaRepository<HrmSchoolSite, UUID> {
  Optional<HrmSchoolSite> findFirstByOrderByUpdatedAtDesc();
}
