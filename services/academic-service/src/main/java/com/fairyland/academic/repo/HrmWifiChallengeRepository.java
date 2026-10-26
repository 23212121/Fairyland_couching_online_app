package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmWifiChallenge;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmWifiChallengeRepository extends JpaRepository<HrmWifiChallenge, UUID> {
  Optional<HrmWifiChallenge> findByTokenAndPersonIdAndConsumedFalse(String token, UUID personId);
}
