package com.fairyland.academic.repo;

import com.fairyland.academic.domain.StudentRecord;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface StudentRecordRepository extends JpaRepository<StudentRecord, UUID> {
  List<StudentRecord> findAllByOrderByCreatedAtDesc();

  boolean existsByUsername(String username);

  Optional<StudentRecord> findByUserId(UUID userId);

  @Query(
      """
      SELECT s.userId FROM StudentRecord s
      WHERE lower(s.fullName) LIKE lower(concat('%', :q, '%'))
         OR lower(s.studentCode) LIKE lower(concat('%', :q, '%'))
         OR lower(s.username) LIKE lower(concat('%', :q, '%'))
      """)
  List<UUID> searchUserIds(String q);
}
