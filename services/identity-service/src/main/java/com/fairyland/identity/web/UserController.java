package com.fairyland.identity.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.Role;
import com.fairyland.identity.dto.IdentityDtos.CreateUserRequest;
import com.fairyland.identity.dto.IdentityDtos.UpdateUserRequest;
import com.fairyland.identity.dto.IdentityDtos.UserResponse;
import com.fairyland.identity.service.UserService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/users")
public class UserController {
  private final UserService userService;

  @Autowired
  public UserController(UserService userService) {
    this.userService = userService;
  }

  @GetMapping("/me")
  public UserResponse me(HttpServletRequest request) {
    return userService.me(CurrentUsers.require(request));
  }

  @GetMapping
  public List<UserResponse> list(@RequestParam(required = false) Role role, HttpServletRequest request) {
    return userService.list(CurrentUsers.require(request), role);
  }

  @PostMapping
  public UserResponse create(@Valid @RequestBody CreateUserRequest body, HttpServletRequest request) {
    return userService.create(CurrentUsers.require(request), body);
  }

  @PatchMapping("/{id}")
  public UserResponse update(@PathVariable UUID id, @RequestBody UpdateUserRequest body, HttpServletRequest request) {
    return userService.update(CurrentUsers.require(request), id, body);
  }
}
