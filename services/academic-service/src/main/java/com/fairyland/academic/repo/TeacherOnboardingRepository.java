package com.fairyland.academic.repo;

import com.fairyland.academic.domain.TeacherOnboarding;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TeacherOnboardingRepository extends JpaRepository<TeacherOnboarding, UUID> {
  List<TeacherOnboarding> findAllByOrderByJoiningDateDesc();

  Optional<TeacherOnboarding> findByUserId(UUID userId);
}
