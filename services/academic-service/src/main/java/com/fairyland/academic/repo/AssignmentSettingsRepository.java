package com.fairyland.academic.repo;

import com.fairyland.academic.domain.AssignmentSettings;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AssignmentSettingsRepository extends JpaRepository<AssignmentSettings, UUID> {}
