package com.fairyland.identity.seed;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.repo.UserRepository;
import com.fairyland.identity.service.AuthService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

@Component
public class SuperAdminSeeder implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(SuperAdminSeeder.class);
  private final UserRepository users;
  private final PasswordEncoder passwordEncoder;
  private final FairylandProperties properties;

  @Autowired
  public SuperAdminSeeder(UserRepository users, PasswordEncoder passwordEncoder, FairylandProperties properties) {
    this.users = users;
    this.passwordEncoder = passwordEncoder;
    this.properties = properties;
  }

  @Override
  public void run(ApplicationArguments args) {
    if (users.existsByRole(Role.SUPER_ADMIN)) {
      return;
    }
    String email = AuthService.normalize(properties.getSeed().getEmail());
    if (users.existsByEmail(email)) {
      log.warn("Super Admin email {} already exists with another role. Seed skipped.", email);
      return;
    }
    UserAccount user = new UserAccount();
    user.setEmail(email);
    user.setFullName(properties.getSeed().getName());
    user.setRole(Role.SUPER_ADMIN);
    user.setPasswordHash(passwordEncoder.encode(properties.getSeed().getPassword()));
    user.setActive(true);
    users.save(user);
    log.info("Seeded Super Admin {}", email);
  }
}
