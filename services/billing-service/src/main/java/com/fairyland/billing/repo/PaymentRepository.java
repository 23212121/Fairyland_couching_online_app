package com.fairyland.billing.repo;

import com.fairyland.billing.domain.Payment;
import com.fairyland.billing.domain.PaymentStatus;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PaymentRepository extends JpaRepository<Payment, UUID> {
  Optional<Payment> findByRazorpayOrderId(String razorpayOrderId);

  Optional<Payment> findByReferenceCode(String referenceCode);

  List<Payment> findByStudentIdOrderByCreatedAtDesc(UUID studentId);

  List<Payment> findAllByOrderByCreatedAtDesc();

  List<Payment> findByStudentIdAndCourseIdAndStatusIn(UUID studentId, UUID courseId, Collection<PaymentStatus> statuses);
}
