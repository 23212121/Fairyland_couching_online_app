package com.fairyland.billing.repo;

import com.fairyland.billing.domain.Payment;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PaymentRepository extends JpaRepository<Payment, UUID> {
  Optional<Payment> findByRazorpayOrderId(String razorpayOrderId);

  List<Payment> findByStudentIdOrderByCreatedAtDesc(UUID studentId);

  List<Payment> findAllByOrderByCreatedAtDesc();
}
