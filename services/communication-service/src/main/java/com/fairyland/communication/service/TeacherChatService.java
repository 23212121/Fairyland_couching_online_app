package com.fairyland.communication.service;

import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.ChatPerson;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.communication.domain.TeacherChatMessage;
import com.fairyland.communication.repo.TeacherChatMessageRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TeacherChatService {
  private final TeacherChatMessageRepository messages;
  private final AcademicClient academic;
  private final IdentityClient identity;
  private final NoticeService notices;
  private final DirectChatHub hub;
  private final ObjectMapper objectMapper;

  public TeacherChatService(
      TeacherChatMessageRepository messages,
      AcademicClient academic,
      IdentityClient identity,
      NoticeService notices,
      DirectChatHub hub,
      ObjectMapper objectMapper) {
    this.messages = messages;
    this.academic = academic;
    this.identity = identity;
    this.notices = notices;
    this.hub = hub;
    this.objectMapper = objectMapper;
  }

  public record PersonView(
      UUID userId, String fullName, boolean hasPhoto, int unreadCount, String lastMessage, Instant lastAt) {}

  public record MessageView(
      UUID id, UUID teacherId, UUID studentId, UUID senderId, String senderName, String body, Instant sentAt, boolean read) {}

  public record UnreadView(int total, List<PersonView> people) {}

  public List<PersonView> roster(AuthenticatedUser user) {
    if (user.role() == Role.TEACHER) {
      return teacherRoster(user.id());
    }
    if (user.role() == Role.STUDENT) {
      return studentRoster(user.id());
    }
    throw new ApiException(HttpStatus.FORBIDDEN, "Student and teacher chat is only for teachers and students");
  }

  public UnreadView unread(AuthenticatedUser user) {
    List<PersonView> people = roster(user);
    int total = people.stream().mapToInt(PersonView::unreadCount).sum();
    return new UnreadView(total, people);
  }

  public List<MessageView> history(AuthenticatedUser user, UUID withUserId) {
    Pair pair = pair(user, withUserId);
    return messages.findTop200ByTeacherIdAndStudentIdOrderBySentAtDesc(pair.teacherId(), pair.studentId()).stream()
        .sorted(Comparator.comparing(TeacherChatMessage::getSentAt))
        .map(TeacherChatService::toView)
        .toList();
  }

  @Transactional
  public List<MessageView> open(AuthenticatedUser user, UUID withUserId) {
    markRead(user, withUserId);
    return history(user, withUserId);
  }

  @Transactional
  public MessageView post(AuthenticatedUser user, UUID withUserId, String raw) {
    String body = raw == null ? "" : raw.trim();
    if (body.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Write a message");
    }
    if (body.length() > 2000) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Message is too long");
    }
    Pair pair = pair(user, withUserId);
    TeacherChatMessage message = new TeacherChatMessage();
    message.setTeacherId(pair.teacherId());
    message.setStudentId(pair.studentId());
    message.setSenderId(user.id());
    message.setSenderName(nameOf(user));
    message.setBody(body);
    messages.save(message);
    MessageView view = toView(message);
    UUID recipient = user.id().equals(pair.teacherId()) ? pair.studentId() : pair.teacherId();
    notifyRecipient(user, recipient, view);
    push(recipient, view);
    push(user.id(), view);
    return view;
  }

  @Transactional
  public void markRead(AuthenticatedUser user, UUID withUserId) {
    Pair pair = pair(user, withUserId);
    Instant now = Instant.now();
    for (TeacherChatMessage message :
        messages.findByTeacherIdAndStudentIdAndSenderIdNotAndReadAtIsNull(pair.teacherId(), pair.studentId(), user.id())) {
      message.setReadAt(now);
    }
  }

  private List<PersonView> teacherRoster(UUID teacherId) {
    List<PersonView> rows = new ArrayList<>();
    for (ChatPerson person : academic.teacherChatStudents(teacherId)) {
      rows.add(personView(teacherId, person.userId(), person, true));
    }
    rows.sort(Comparator.comparingInt(PersonView::unreadCount).reversed().thenComparing(PersonView::fullName, String.CASE_INSENSITIVE_ORDER));
    return rows;
  }

  private List<PersonView> studentRoster(UUID studentId) {
    List<PersonView> rows = new ArrayList<>();
    for (ChatPerson person : academic.studentChatTeachers(studentId)) {
      rows.add(personView(person.userId(), studentId, person, false));
    }
    rows.sort(Comparator.comparingInt(PersonView::unreadCount).reversed().thenComparing(PersonView::fullName, String.CASE_INSENSITIVE_ORDER));
    return rows;
  }

  private PersonView personView(UUID teacherId, UUID studentId, ChatPerson person, boolean teacherView) {
    UUID otherSender = teacherView ? studentId : teacherId;
    int unread = (int) messages.countByTeacherIdAndStudentIdAndSenderIdAndReadAtIsNull(teacherId, studentId, otherSender);
    List<TeacherChatMessage> latest = messages.findTop200ByTeacherIdAndStudentIdOrderBySentAtDesc(teacherId, studentId);
    TeacherChatMessage last = latest.isEmpty() ? null : latest.get(0);
    return new PersonView(
        person.userId(),
        person.fullName(),
        person.hasPhoto(),
        unread,
        last == null ? null : last.getBody(),
        last == null ? null : last.getSentAt());
  }

  private Pair pair(AuthenticatedUser user, UUID withUserId) {
    if (withUserId == null || withUserId.equals(user.id())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the person you want to message");
    }
    UUID teacherId;
    UUID studentId;
    if (user.role() == Role.TEACHER) {
      teacherId = user.id();
      studentId = withUserId;
    } else if (user.role() == Role.STUDENT) {
      teacherId = withUserId;
      studentId = user.id();
    } else {
      throw new ApiException(HttpStatus.FORBIDDEN, "Student and teacher chat is only for teachers and students");
    }
    if (!academic.teacherChatAllowed(teacherId, studentId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can only chat with your assigned teacher or student");
    }
    return new Pair(teacherId, studentId);
  }

  private void notifyRecipient(AuthenticatedUser sender, UUID recipient, MessageView view) {
    try {
      UserInfo user = identity.user(recipient);
      String title = sender.role() == Role.STUDENT ? "New student message" : "New teacher reply";
      String body = nameOf(sender) + ": " + view.body();
      notices.notifyUser(user.id(), user.email(), "CHAT", sender.id().toString(), title, body);
    } catch (RuntimeException ignored) {
    }
  }

  private void push(UUID userId, MessageView view) {
    try {
      hub.notifyUser(userId, objectMapper.writeValueAsString(view));
    } catch (Exception ignored) {
    }
  }

  private static String nameOf(AuthenticatedUser user) {
    return user.fullName() == null || user.fullName().isBlank() ? "Member" : user.fullName();
  }

  private static MessageView toView(TeacherChatMessage message) {
    return new MessageView(
        message.getId(),
        message.getTeacherId(),
        message.getStudentId(),
        message.getSenderId(),
        message.getSenderName(),
        message.getBody(),
        message.getSentAt(),
        message.getReadAt() != null);
  }

  private record Pair(UUID teacherId, UUID studentId) {}
}
