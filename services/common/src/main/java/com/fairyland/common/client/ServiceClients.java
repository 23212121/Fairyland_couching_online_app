package com.fairyland.common.client;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.AccountUpdate;
import com.fairyland.common.dto.InternalDtos.CourseInfo;
import com.fairyland.common.dto.InternalDtos.CourseQuote;
import com.fairyland.common.dto.InternalDtos.RecipientList;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.dto.InternalDtos.ProvisionUserRequest;
import com.fairyland.common.dto.InternalDtos.UserLookupRequest;
import com.fairyland.common.security.AuthHeaders;
import java.util.List;
import java.util.UUID;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.HttpStatus;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

public final class ServiceClients {
  private ServiceClients() {}

  public static class AcademicClient {
    private final RestClient rest;
    private final String token;

    public AcademicClient(FairylandProperties properties) {
      this.token = properties.getInternalToken();
      this.rest = RestClient.builder().baseUrl(properties.getAcademicUrl()).build();
    }

    public CourseInfo course(UUID id) {
      return get("/internal/courses/{id}", CourseInfo.class, id);
    }

    public CourseQuote quote(UUID courseId, UUID planId) {
      try {
        var spec = rest.get()
            .uri(builder -> {
              var path = builder.path("/internal/courses/{id}/quote");
              if (planId != null) {
                path.queryParam("planId", planId);
              }
              return path.build(courseId);
            })
            .header(AuthHeaders.INTERNAL, token);
        return spec.retrieve().body(CourseQuote.class);
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }

    public SubjectInfo subject(UUID id) {
      return get("/internal/subjects/{id}", SubjectInfo.class, id);
    }

    public SubjectInfo schedulingSubject(UUID id, UUID createdBy) {
      return get("/internal/scheduling-subjects/{id}?createdBy={createdBy}", SubjectInfo.class, id, createdBy);
    }

    public AccessInfo access(UUID courseId, UUID userId, Role role) {
      return get("/internal/access?courseId={courseId}&userId={userId}&role={role}", AccessInfo.class, courseId, userId, role.name());
    }

    public List<UUID> recipients(UUID courseId) {
      return get("/internal/courses/{id}/recipients", RecipientList.class, courseId).userIds();
    }

    private <T> T get(String uri, Class<T> type, Object... vars) {
      try {
        return rest.get().uri(uri, vars).header(AuthHeaders.INTERNAL, token).retrieve().body(type);
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }
  }

  public static class IdentityClient {
    private final RestClient rest;
    private final String token;

    public IdentityClient(FairylandProperties properties) {
      this.token = properties.getInternalToken();
      this.rest = RestClient.builder().baseUrl(properties.getIdentityUrl()).build();
    }

    public UserInfo user(UUID id) {
      try {
        return rest.get().uri("/internal/users/{id}", id).header(AuthHeaders.INTERNAL, token).retrieve().body(UserInfo.class);
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }

    public List<UserInfo> byRole(Role role) {
      try {
        List<UserInfo> users = rest.get()
            .uri("/internal/users?role={role}", role.name())
            .header(AuthHeaders.INTERNAL, token)
            .retrieve()
            .body(new ParameterizedTypeReference<>() {});
        return users == null ? List.of() : users;
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }

    public void updateAccount(UUID id, String fullName, String phone, boolean active) {
      try {
        rest.put()
            .uri("/internal/users/{id}", id)
            .header(AuthHeaders.INTERNAL, token)
            .body(new AccountUpdate(fullName, phone, active))
            .retrieve()
            .toBodilessEntity();
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }

    public UserInfo provision(ProvisionUserRequest request) {
      try {
        return rest.post()
            .uri("/internal/users")
            .header(AuthHeaders.INTERNAL, token)
            .body(request)
            .retrieve()
            .body(UserInfo.class);
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }

    public void assignPublicId(UUID userId, String publicId) {
      try {
        rest.put()
            .uri("/internal/users/{id}/public-id", userId)
            .header(AuthHeaders.INTERNAL, token)
            .body(new com.fairyland.common.dto.InternalDtos.AssignPublicIdRequest(publicId))
            .retrieve()
            .toBodilessEntity();
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }

    public List<UserInfo> lookup(List<UUID> ids) {
      try {
        return rest.post()
            .uri("/internal/users/lookup")
            .header(AuthHeaders.INTERNAL, token)
            .body(new UserLookupRequest(ids))
            .retrieve()
            .body(new ParameterizedTypeReference<>() {});
      } catch (RestClientResponseException ex) {
        throw map(ex);
      }
    }
  }

  private static ApiException map(RestClientResponseException ex) {
    HttpStatus status = HttpStatus.resolve(ex.getStatusCode().value());
    if (status != null && status.is4xxClientError()) {
      return new ApiException(status, "Request was rejected");
    }
    return new ApiException(HttpStatus.BAD_GATEWAY, "A related service is unavailable");
  }
}
