package com.fairyland.identity.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.Role;
import com.fairyland.common.dto.InternalDtos.AccountUpdate;
import com.fairyland.common.dto.InternalDtos.AssignPublicIdRequest;
import com.fairyland.common.dto.InternalDtos.ProvisionUserRequest;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.dto.InternalDtos.UserLookupRequest;
import com.fairyland.identity.domain.UserAccount;
import com.fairyland.identity.service.UserService;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/internal/users")
public class InternalUserController {
  private final UserService userService;

  @Autowired
  public InternalUserController(UserService userService) {
    this.userService = userService;
  }

  @GetMapping("/{id}")
  public UserInfo get(@PathVariable UUID id) {
    return toInfo(userService.load(id));
  }

  @GetMapping
  public List<UserInfo> byRole(@RequestParam Role role) {
    return userService.findByRole(role).stream().map(InternalUserController::toInfo).toList();
  }

  @PutMapping("/{id}")
  public UserInfo update(@PathVariable UUID id, @RequestBody AccountUpdate request) {
    return toInfo(userService.updateAccount(id, request.fullName(), request.phone(), request.active()));
  }

  @PutMapping("/{id}/public-id")
  public UserInfo assignPublicId(@PathVariable UUID id, @RequestBody AssignPublicIdRequest request) {
    return toInfo(userService.assignPublicId(id, request.publicId()));
  }

  @PostMapping
  public UserInfo provision(@RequestBody ProvisionUserRequest request) {
    return toInfo(userService.provision(request.fullName(), request.email(), request.phone(), request.password(), request.active()));
  }

  @PostMapping("/lookup")
  public List<UserInfo> lookup(@RequestBody UserLookupRequest request) {
    if (request.ids() == null || request.ids().isEmpty()) {
      return List.of();
    }
    return userService.findAll(request.ids()).stream().map(InternalUserController::toInfo).toList();
  }

  private static UserInfo toInfo(UserAccount user) {
    return new UserInfo(
        user.getId(),
        user.getEmail(),
        user.getFullName(),
        user.getRole(),
        user.getPublicId(),
        user.getStudentType(),
        user.getPhone());
  }
}
