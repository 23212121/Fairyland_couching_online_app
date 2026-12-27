package com.fairyland.identity.repo;

import com.fairyland.common.Role;
import com.fairyland.identity.domain.UserAccount;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UserRepository extends JpaRepository<UserAccount, UUID> {
  Optional<UserAccount> findByEmail(String email);

  Optional<UserAccount> findByPhone(String phone);

  List<UserAccount> findAllByPhone(String phone);

  Optional<UserAccount> findByPublicIdIgnoreCase(String publicId);

  java.util.List<UserAccount> findByPhoneIsNotNull();

  boolean existsByEmail(String email);

  boolean existsByPhone(String phone);

  boolean existsByRole(Role role);

  List<UserAccount> findByRoleOrderByCreatedAtDesc(Role role);

  List<UserAccount> findByRoleInOrderByCreatedAtDesc(Collection<Role> roles);

  List<UserAccount> findAllByOrderByCreatedAtDesc();

  List<UserAccount> findByIdIn(Collection<UUID> ids);
}
