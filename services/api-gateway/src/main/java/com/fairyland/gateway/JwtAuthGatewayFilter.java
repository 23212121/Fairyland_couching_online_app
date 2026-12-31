package com.fairyland.gateway;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.security.AuthHeaders;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.security.JwtService;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import org.springframework.core.Ordered;
import org.springframework.core.io.buffer.DataBuffer;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

@Component
public class JwtAuthGatewayFilter implements org.springframework.cloud.gateway.filter.GlobalFilter, Ordered {
  private final JwtService jwtService;

  @Autowired
  public JwtAuthGatewayFilter(JwtService jwtService) {
    this.jwtService = jwtService;
  }

  @Override
  public int getOrder() {
    return -100;
  }

  @Override
  public Mono<Void> filter(ServerWebExchange exchange, org.springframework.cloud.gateway.filter.GatewayFilterChain chain) {
    ServerHttpRequest request = exchange.getRequest();
    if (request.getMethod() == HttpMethod.OPTIONS || isPublic(request.getURI().getPath())) {
      return chain.filter(stripIdentityHeaders(exchange));
    }
    String rawToken = bearerToken(request);
    if (rawToken == null) {
      return unauthorized(exchange, "Sign in required");
    }
    try {
      AuthenticatedUser user = jwtService.parse(rawToken);
      ServerHttpRequest mutated = request.mutate().headers(headers -> {
        headers.remove(AuthHeaders.USER_ID);
        headers.remove(AuthHeaders.USER_ROLE);
        headers.remove(AuthHeaders.USER_EMAIL);
        headers.remove(AuthHeaders.USER_NAME);
        headers.remove(AuthHeaders.STUDENT_TYPE);
        headers.remove(AuthHeaders.INTERNAL);
        headers.set(AuthHeaders.USER_ID, user.id().toString());
        headers.set(AuthHeaders.USER_ROLE, user.role().name());
        headers.set(AuthHeaders.USER_EMAIL, user.email() == null ? "" : user.email());
        headers.set(AuthHeaders.USER_NAME, user.fullName() == null ? "" : user.fullName());
        if (user.studentType() != null) {
          headers.set(AuthHeaders.STUDENT_TYPE, user.studentType().name());
        }
      }).build();
      return chain.filter(exchange.mutate().request(mutated).build());
    } catch (RuntimeException ex) {
      return unauthorized(exchange, "Session expired");
    }
  }

  private ServerWebExchange stripIdentityHeaders(ServerWebExchange exchange) {
    ServerHttpRequest mutated = exchange.getRequest().mutate().headers(headers -> {
      headers.remove(AuthHeaders.USER_ID);
      headers.remove(AuthHeaders.USER_ROLE);
      headers.remove(AuthHeaders.USER_EMAIL);
      headers.remove(AuthHeaders.USER_NAME);
      headers.remove(AuthHeaders.STUDENT_TYPE);
      headers.remove(AuthHeaders.INTERNAL);
    }).build();
    return exchange.mutate().request(mutated).build();
  }

  private String bearerToken(ServerHttpRequest request) {
    String header = request.getHeaders().getFirst(HttpHeaders.AUTHORIZATION);
    if (header != null && header.startsWith("Bearer ")) {
      return header.substring(7);
    }
    if (request.getMethod() == HttpMethod.GET && allowsQueryToken(request.getURI().getPath())) {
      // Do not use getQueryParams().getFirst() for JWTs — Spring truncates long values (~256 chars).
      String query = queryParamFromUri(request.getURI().getRawQuery(), "access_token");
      if (query != null && !query.isBlank()) {
        return query.trim();
      }
    }
    return null;
  }

  private static String queryParamFromUri(String rawQuery, String name) {
    if (rawQuery == null || rawQuery.isEmpty()) {
      return null;
    }
    final String prefix = name + "=";
    int paramAt = rawQuery.indexOf(prefix);
    while (paramAt >= 0) {
      if (paramAt == 0 || rawQuery.charAt(paramAt - 1) == '&') {
        break;
      }
      paramAt = rawQuery.indexOf(prefix, paramAt + 1);
    }
    if (paramAt < 0) {
      return null;
    }
    int start = paramAt + prefix.length();
    int end = rawQuery.indexOf('&', start);
    String value = end < 0 ? rawQuery.substring(start) : rawQuery.substring(start, end);
    try {
      return URLDecoder.decode(value, StandardCharsets.UTF_8);
    } catch (IllegalArgumentException ex) {
      return value;
    }
  }

  private boolean allowsQueryToken(String path) {
    return path.endsWith("/file") || path.endsWith("/image") || "/ws/chat".equals(path);
  }

  private boolean isPublic(String path) {
    return "/".equals(path)
        || "/health".equals(path)
        || "/api/auth/login".equals(path)
        || "/api/auth/student/login".equals(path)
        || "/api/auth/student/register".equals(path)
        || "/api/auth/refresh".equals(path)
        || "/api/auth/logout".equals(path)
        || "/api/auth/reset-password".equals(path)
        || "/api/auth/reset-password-otp".equals(path)
        || "/api/auth/send-otp".equals(path)
        || "/api/auth/verify-otp".equals(path)
        || "/api/auth/check-otp".equals(path)
        || "/api/auth/otp/send".equals(path)
        || "/api/auth/otp/verify".equals(path)
        || "/api/payments/webhook/razorpay".equals(path)
        || "/api/coaching/payments/webhook".equals(path);
  }

  private Mono<Void> unauthorized(ServerWebExchange exchange, String message) {
    byte[] body = ("{\"message\":\"" + message + "\"}").getBytes(StandardCharsets.UTF_8);
    exchange.getResponse().setStatusCode(HttpStatus.UNAUTHORIZED);
    exchange.getResponse().getHeaders().add(HttpHeaders.CONTENT_TYPE, "application/json");
    DataBuffer buffer = exchange.getResponse().bufferFactory().wrap(body);
    return exchange.getResponse().writeWith(Mono.just(buffer));
  }
}
