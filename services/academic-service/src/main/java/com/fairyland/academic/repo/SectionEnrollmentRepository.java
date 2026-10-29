package com.fairyland.academic.repo;

import com.fairyland.academic.domain.SectionEnrollment;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SectionEnrollmentRepository extends JpaRepository<SectionEnrollment, UUID> {
  List<SectionEnrollment> findBySectionIdAndStatus(UUID sectionId, String status);

  long countBySectionIdAndStatus(UUID sectionId, String status);

  Optional<SectionEnrollment> findBySectionIdAndStudentUserId(UUID sectionId, UUID studentUserId);

  List<SectionEnrollment> findByStudentUserIdAndStatus(UUID studentUserId, String status);

  @Query(
      """
      SELECT e FROM SectionEnrollment e
      WHERE e.sectionId IN :sectionIds
        AND (:sectionId IS NULL OR e.sectionId = :sectionId)
        AND (:status IS NULL OR e.status = :status)
      """)
  Page<SectionEnrollment> searchForClass(
      @Param("sectionIds") Collection<UUID> sectionIds,
      @Param("sectionId") UUID sectionId,
      @Param("status") String status,
      Pageable pageable);

  @Query(
      """
      SELECT e FROM SectionEnrollment e
      WHERE e.sectionId IN :sectionIds
        AND (:sectionId IS NULL OR e.sectionId = :sectionId)
        AND (:status IS NULL OR e.status = :status)
        AND e.studentUserId IN :userIds
      """)
  Page<SectionEnrollment> searchForClassAndUsers(
      @Param("sectionIds") Collection<UUID> sectionIds,
      @Param("sectionId") UUID sectionId,
      @Param("status") String status,
      @Param("userIds") Collection<UUID> userIds,
      Pageable pageable);
}
