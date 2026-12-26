package com.fairyland.identity.repo;

import com.fairyland.identity.domain.LoginOtp;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LoginOtpRepository extends JpaRepository<LoginOtp, UUID> {
  Optional<LoginOtp> findFirstByDestinationAndVerifiedFalseOrderByCreatedAtDesc(String destination);
}
