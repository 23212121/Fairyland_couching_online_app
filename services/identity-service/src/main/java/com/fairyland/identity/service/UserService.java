package com.fairyland.identity.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.Role;
import com.fairyland.common.StudentType;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.events.DomainEvents.UserCreatedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.dto.IdentityDtos.CreateUserRequest;
import com.fairyland.identity.dto.IdentityDtos.UpdateUserRequest;
import com.fairyland.identity.dto.IdentityDtos.UserResponse;
import com.fairyland.common.ids.PublicIdGenerator;
import com.fairyland.identity.repo.UserRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserService {
  private final UserRepository users;
  private final PasswordEncoder passwordEncoder;
  private final EventPublisher events;

  @PersistenceContext
  private EntityManager entityManager;

  @Autowired
  public UserService(UserRepository users, PasswordEncoder passwordEncoder, EventPublisher events) {
    this.users = users;
    this.passwordEncoder = passwordEncoder;
    this.events = events;
  }

  public UserResponse me(AuthenticatedUser actor) {
    return toResponse(load(actor.id()));
  }

  public List<UserResponse> list(AuthenticatedUser actor, Role role) {
    if (actor.role() == Role.SUPER_ADMIN) {
      List<UserAccount> found = role == null
          ? users.findAllByOrderByCreatedAtDesc()
          : users.findByRoleOrderByCreatedAtDesc(role);
      return found.stream().map(UserService::toResponse).toList();
    }
    if (actor.role() == Role.ADMIN) {
      if (role == Role.SUPER_ADMIN || role == Role.ADMIN) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You cannot list those accounts");
      }
      List<UserAccount> found = role == null
          ? users.findByRoleInOrderByCreatedAtDesc(List.of(Role.TEACHER, Role.STUDENT))
          : users.findByRoleOrderByCreatedAtDesc(role);
      return found.stream().map(UserService::toResponse).toList();
    }
    if (actor.role() == Role.TEACHER) {
      if (role == Role.STUDENT) {
        return users.findByRoleOrderByCreatedAtDesc(Role.STUDENT).stream().map(UserService::toResponse).toList();
      }
      if (role == null || role == Role.TEACHER) {
        return List.of(toResponse(load(actor.id())));
      }
    }
    throw new ApiException(HttpStatus.FORBIDDEN, "You cannot list accounts");
  }

  @Transactional
  public UserResponse create(AuthenticatedUser actor, CreateUserRequest request) {
    ensureCanCreate(actor, request.role());
    String email = AuthService.normalize(request.email());
    if (users.existsByEmail(email)) {
      throw new ApiException(HttpStatus.CONFLICT, "An account with that email already exists");
    }
    UserAccount user = new UserAccount();
    user.setEmail(email);
    user.setFullName(request.fullName().trim());
    user.setPhone(blankToNull(request.phone()));
    user.setRole(request.role());
    if (request.role() == Role.STUDENT) {
      user.setStudentType(request.studentType() == null ? StudentType.COACHING : request.studentType());
    }
    user.setPasswordHash(passwordEncoder.encode(request.password()));
    user.setActive(true);
    user.setPublicId(nextUserPublicId());
    users.save(user);
    events.publish("user.created", new UserCreatedEvent(user.getId(), user.getEmail(), user.getFullName(), user.getRole().name()));
    return toResponse(user);
  }

  @Transactional
  public UserResponse update(AuthenticatedUser actor, UUID id, UpdateUserRequest request) {
    UserAccount user = load(id);
    if (request.active() != null) {
      if (actor.id().equals(user.getId()) && !request.active()) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "You cannot disable your own account");
      }
      if (actor.role() == Role.ADMIN && user.getRole().isAdmin()) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You cannot change that account");
      }
      if (actor.role() != Role.SUPER_ADMIN && actor.role() != Role.ADMIN) {
        throw new ApiException(HttpStatus.FORBIDDEN, "You cannot change that account");
      }
      user.setActive(request.active());
    }
    return toResponse(users.save(user));
  }

  public UserAccount load(UUID id) {
    return users.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Account not found"));
  }

  public List<UserAccount> findAll(Collection<UUID> ids) {
    return users.findByIdIn(ids);
  }

  public List<UserAccount> findByRole(Role role) {
    return users.findByRoleOrderByCreatedAtDesc(role);
  }

  @Transactional
  public UserAccount updateAccount(UUID id, String fullName, String phone, Boolean active) {
    UserAccount user = load(id);
    if (fullName != null && !fullName.isBlank()) {
      user.setFullName(fullName.trim());
    }
    if (phone != null) {
      user.setPhone(blankToNull(phone));
    }
    if (active != null) {
      user.setActive(active);
    }
    return users.save(user);
  }

  @Transactional
  public UserAccount provision(String fullName, String email, String phone, String password, boolean active) {
    String normalized = AuthService.normalize(email);
    if (users.existsByEmail(normalized)) {
      throw new ApiException(HttpStatus.CONFLICT, "An account with that email already exists");
    }
    if (password == null || password.length() < 8 || password.length() > 80) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a password of 8 to 80 characters");
    }
    UserAccount user = new UserAccount();
    user.setEmail(normalized);
    user.setFullName(fullName.trim());
    user.setPhone(blankToNull(phone));
    user.setRole(Role.STUDENT);
    user.setStudentType(StudentType.SCHOOL);
    user.setPasswordHash(passwordEncoder.encode(password));
    user.setActive(active);
    user.setPublicId(nextUserPublicId());
    users.save(user);
    events.publish("user.created", new UserCreatedEvent(user.getId(), user.getEmail(), user.getFullName(), user.getRole().name()));
    return user;
  }

  @Transactional
  public UserAccount ensurePublicId(UserAccount user) {
    if (user.getPublicId() != null && !user.getPublicId().isBlank()) {
      return user;
    }
    user.setPublicId(nextUserPublicId());
    return users.save(user);
  }

  @Transactional
  public UserAccount assignPublicId(UUID id, String publicId) {
    UserAccount user = load(id);
    if (publicId == null || publicId.isBlank()) {
      return user;
    }
    if (user.getPublicId() == null || user.getPublicId().isBlank()) {
      user.setPublicId(publicId.trim());
      return users.save(user);
    }
    return user;
  }

  private String nextUserPublicId() {
    return PublicIdGenerator.next(entityManager, "user_public_id_seq", "USR-");
  }

  private void ensureCanCreate(AuthenticatedUser actor, Role role) {
    if (role == Role.SUPER_ADMIN) {
      throw new ApiException(HttpStatus.FORBIDDEN, "The Super Admin account is created from configuration");
    }
    if (actor.role() == Role.SUPER_ADMIN) {
      return;
    }
    if (actor.role() == Role.ADMIN && (role == Role.TEACHER || role == Role.STUDENT)) {
      return;
    }
    throw new ApiException(HttpStatus.FORBIDDEN, "You cannot create that account");
  }

  public static UserResponse toResponse(UserAccount user) {
    return new UserResponse(
        user.getId(),
        user.getPublicId(),
        user.getFullName(),
        user.getEmail(),
        user.getPhone(),
        user.getRole(),
        user.getStudentType(),
        user.isActive(),
        user.getCreatedAt());
  }

  private static String blankToNull(String value) {
    if (value == null || value.isBlank()) {
      return null;
    }
    return value.trim();
  }
}
