package com.fairyland.academic.repo;

import com.fairyland.academic.domain.HrmNotice;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface HrmNoticeRepository extends JpaRepository<HrmNotice, UUID> {}
