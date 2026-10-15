package com.fairyland.common.security;

import com.fairyland.common.Role;
import java.util.UUID;

public record AuthenticatedUser(UUID id, Role role, String email, String fullName) {}
