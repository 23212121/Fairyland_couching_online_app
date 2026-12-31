package com.fairyland.common.client;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.AccountUpdate;
import com.fairyland.common.dto.InternalDtos.BatchInfo;
import com.fairyland.common.dto.InternalDtos.CourseInfo;
import com.fairyland.common.dto.InternalDtos.CourseQuote;
import com.fairyland.common.dto.InternalDtos.IdList;
import com.fairyland.common.dto.InternalDtos.LiveClassScheduleInfo;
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

    public LiveClassScheduleInfo liveClassSchedule(
        UUID courseId, UUID catalogSubjectId, UUID teacherId, UUID batchId, UUID actorId) {
      return liveClassSchedule(courseId, catalogSubjectId, null, null, teacherId, actorId);
    }

    public LiveClassScheduleInfo liveClassSchedule(
        UUID courseId, UUID catalogSubjectId, UUID subjectId, UUID chapterId, UUID teacherId, UUID actorId) {
      try {
        return rest.get()
            .uri(uriBuilder -> {
              var builder = uriBuilder
                  .path("/internal/live-class/schedule")
                  .queryParam("courseId", courseId)
                  .queryParam("teacherId", teacherId)
                  .queryParam("actorId", actorId);
              if (catalogSubjectId != null) {
                builder.queryParam("catalogSubjectId", catalogSubjectId);
              }
              if (subjectId != null) {
                builder.queryParam("subjectId", subjectId);
              }
              if (chapterId != null) {
                builder.queryParam("chapterId", chapterId);
              }
              return builder.build();
            })
            .header(AuthHeaders.INTERNAL, token)
            .retrieve()
            .body(LiveClassScheduleInfo.class);
      } catch (RestClientResponseException ex) {
        throw mapMessage(ex);
      }
    }

    public List<UUID> studentBatchIds(UUID studentId) {
      List<UUID> ids = get("/internal/students/{id}/batch-ids", IdList.class, studentId).ids();
      return ids == null ? List.of() : ids;
    }

    public List<UUID> batchStudentIds(UUID batchId) {
      List<UUID> ids = get("/internal/batches/{id}/student-ids", IdList.class, batchId).ids();
      return ids == null ? List.of() : ids;
    }

    public BatchInfo batch(UUID batchId) {
      return get("/internal/batches/{id}", BatchInfo.class, batchId);
    }

    public List<com.fairyland.common.dto.InternalDtos.ChatPerson> teacherChatStudents(UUID teacherId) {
      var people = get("/internal/chat/teachers/{id}/students", com.fairyland.common.dto.InternalDtos.ChatPeople.class, teacherId).people();
      return people == null ? List.of() : people;
    }

    public List<com.fairyland.common.dto.InternalDtos.ChatPerson> studentChatTeachers(UUID studentId) {
      var people = get("/internal/chat/students/{id}/teachers", com.fairyland.common.dto.InternalDtos.ChatPeople.class, studentId).people();
      return people == null ? List.of() : people;
    }

    public boolean teacherChatAllowed(UUID teacherId, UUID studentId) {
      return get(
              "/internal/chat/allowed?teacherId={teacherId}&studentId={studentId}",
              com.fairyland.common.dto.InternalDtos.ChatAllowed.class,
              teacherId,
              studentId)
          .allowed();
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

  private static ApiException mapMessage(RestClientResponseException ex) {
    HttpStatus status = HttpStatus.resolve(ex.getStatusCode().value());
    String body = ex.getResponseBodyAsString();
    String message = "Request was rejected";
    if (body != null) {
      int start = body.indexOf("\"message\":\"");
      if (start >= 0) {
        int from = start + 11;
        int end = body.indexOf('"', from);
        if (end > from) {
          message = body.substring(from, end);
        }
      }
    }
    if (status != null && status.is4xxClientError()) {
      return new ApiException(status, message);
    }
    return new ApiException(HttpStatus.BAD_GATEWAY, "A related service is unavailable");
  }
}
