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
    String email = properties.getSeed().getEmail();
    String password = properties.getSeed().getPassword();
    if (email == null || email.isBlank() || password == null || password.isBlank()) {
      log.info("Super Admin seed skipped. Insert the account from SQL, or set SUPER_ADMIN_EMAIL and SUPER_ADMIN_PASSWORD.");
      return;
    }
    email = AuthService.normalize(email);
    if (users.existsByEmail(email)) {
      log.warn("Super Admin email {} already exists with another role. Seed skipped.", email);
      return;
    }
    String name = properties.getSeed().getName();
    UserAccount user = new UserAccount();
    user.setEmail(email);
    user.setFullName(name == null || name.isBlank() ? email : name.trim());
    user.setRole(Role.SUPER_ADMIN);
    user.setPasswordHash(passwordEncoder.encode(password));
    user.setActive(true);
    users.save(user);
    log.info("Seeded Super Admin {}", email);
  }
}
