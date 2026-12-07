package com.fairyland.identity.seed;

import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.repo.UserRepository;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
@Order(20)
public class StudentPortalSeeder implements ApplicationRunner {
  private static final Logger log = LoggerFactory.getLogger(StudentPortalSeeder.class);
  private final UserRepository users;
  private final PasswordEncoder passwords;

  @Value("${school.student.id:c1000000-0000-4000-8000-000000000101}")
  private String schoolId;
  @Value("${school.student.email:school.student@fairyland.local}")
  private String schoolEmail;
  @Value("${school.student.password:Student@123}")
  private String schoolPassword;
  @Value("${school.student.name:School Student}")
  private String schoolName;
  @Value("${school.student.phone:9000002101}")
  private String schoolPhone;
  @Value("${school.existing-emails:}")
  private String schoolExisting;

  @Value("${coaching.student.id:c1000000-0000-4000-8000-000000000201}")
  private String coachingId;
  @Value("${coaching.student.email:coaching.student@fairyland.local}")
  private String coachingEmail;
  @Value("${coaching.student.password:Student@123}")
  private String coachingPassword;
  @Value("${coaching.student.name:Coaching Student}")
  private String coachingName;
  @Value("${coaching.student.phone:9000002201}")
  private String coachingPhone;
  @Value("${coaching.existing-emails:}")
  private String coachingExisting;

  public StudentPortalSeeder(UserRepository users, PasswordEncoder passwords) {
    this.users = users;
    this.passwords = passwords;
  }

  @Override
  @Transactional
  public void run(ApplicationArguments args) {
    ensureStudent(schoolId, schoolEmail, schoolPassword, schoolName, schoolPhone, StudentType.SCHOOL);
    ensureStudent(coachingId, coachingEmail, coachingPassword, coachingName, coachingPhone, StudentType.COACHING);
    tagExisting(schoolExisting, StudentType.SCHOOL);
    tagExisting(coachingExisting, StudentType.COACHING);
  }

  private void ensureStudent(
      String id, String email, String password, String name, String phone, StudentType type) {
    String normalized = email.trim().toLowerCase();
    UserAccount user = users.findByEmail(normalized).orElseGet(UserAccount::new);
    boolean created = user.getId() == null;
    if (created) {
      user.setId(UUID.fromString(id));
      user.setEmail(normalized);
      user.setPasswordHash(passwords.encode(password));
    }
    user.setFullName(name);
    user.setPhone(phone);
    user.setRole(Role.STUDENT);
    user.setStudentType(type);
    user.setActive(true);
    users.save(user);
    log.info("{} {} student {}", created ? "Created" : "Updated", type, normalized);
  }

  private void tagExisting(String csv, StudentType type) {
    if (csv == null || csv.isBlank()) {
      return;
    }
    for (String raw : csv.split(",")) {
      String email = raw.trim().toLowerCase();
      if (email.isEmpty()) {
        continue;
      }
      users.findByEmail(email).ifPresent(user -> {
        if (user.getRole() == Role.STUDENT && user.getStudentType() != type) {
          user.setStudentType(type);
          users.save(user);
          log.info("Tagged {} as {}", email, type);
        }
      });
    }
  }
}
