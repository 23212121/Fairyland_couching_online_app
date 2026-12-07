package com.fairyland.billing.repo;

import com.fairyland.billing.domain.PaymentVerification;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PaymentVerificationRepository extends JpaRepository<PaymentVerification, UUID> {
  List<PaymentVerification> findByPaymentIdOrderByCreatedAtDesc(UUID paymentId);
}
