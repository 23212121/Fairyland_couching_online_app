package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentFeeAccount;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StudentFeeAccountRepository extends JpaRepository<StudentFeeAccount, UUID> {
  Optional<StudentFeeAccount> findByStudentId(UUID studentId);

  List<StudentFeeAccount> findByStudentIdIn(Collection<UUID> studentIds);
}
