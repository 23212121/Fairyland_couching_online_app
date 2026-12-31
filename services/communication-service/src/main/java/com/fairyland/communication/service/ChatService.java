package com.fairyland.communication.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.AccessState;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.communication.domain.AppNotification;
import com.fairyland.communication.domain.ChatMessage;
import com.fairyland.communication.repo.ChatMessageRepository;
import com.fairyland.communication.repo.NotificationRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ChatService {
  private final ChatMessageRepository messages;
  private final NotificationRepository notifications;
  private final AcademicClient academic;
  private final ChatHub hub;
  private final ObjectMapper objectMapper;

  @Autowired
  public ChatService(
      ChatMessageRepository messages,
      NotificationRepository notifications,
      AcademicClient academic,
      ChatHub hub,
      ObjectMapper objectMapper) {
    this.messages = messages;
    this.notifications = notifications;
    this.academic = academic;
    this.hub = hub;
    this.objectMapper = objectMapper;
  }

  public record MessageView(UUID id, UUID courseId, UUID senderId, String senderName, String body, Instant sentAt) {}

  public record NotificationView(UUID id, String title, String body, boolean read, Instant createdAt, String type, String referenceId) {}

  public List<MessageView> history(AuthenticatedUser user, UUID courseId) {
    ensureMember(user, courseId);
    return messages.findTop100ByCourseIdOrderBySentAtDesc(courseId).stream()
        .sorted(Comparator.comparing(ChatMessage::getSentAt))
        .map(ChatService::toView)
        .toList();
  }

  @Transactional
  public MessageView post(AuthenticatedUser user, UUID courseId, String body) {
    ensureMember(user, courseId);
    if (body == null || body.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Write a message");
    }
    if (body.length() > 2000) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Message is too long");
    }
    ChatMessage message = new ChatMessage();
    message.setCourseId(courseId);
    message.setSenderId(user.id());
    message.setSenderName(user.fullName() == null ? "Member" : user.fullName());
    message.setBody(body.trim());
    messages.save(message);
    MessageView view = toView(message);
    try {
      hub.broadcast(courseId, objectMapper.writeValueAsString(view));
    } catch (Exception ex) {
      // The saved message is still available through the history request.
    }
    return view;
  }

  public List<NotificationView> notices(AuthenticatedUser user, UUID userId) {
    UUID target = user.id();
    if (userId != null && !userId.equals(user.id())) {
      AccessGuard.requireAdmin(user);
      target = userId;
    }
    return notifications.findTop100ByUserIdOrderByCreatedAtDesc(target).stream()
        .map(item -> new NotificationView(item.getId(), item.getTitle(), item.getBody(), item.isRead(), item.getCreatedAt(), item.getType(), item.getReferenceId()))
        .toList();
  }

  @Transactional
  public void markRead(AuthenticatedUser user, UUID id) {
    AppNotification notice = notifications.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Notice not found"));
    if (!notice.getUserId().equals(user.id())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "That notice is not yours");
    }
    notice.setRead(true);
  }

  public void ensureMember(AuthenticatedUser user, UUID courseId) {
    AccessInfo access = academic.access(courseId, user.id(), user.role());
    boolean allowed = user.role().isAdmin()
        || (user.role() == com.fairyland.common.Role.TEACHER && access.state() == AccessState.ACTIVE)
        || access.state().enrolled();
    if (!allowed) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Join the course before opening chat");
    }
  }

  private static MessageView toView(ChatMessage message) {
    return new MessageView(message.getId(), message.getCourseId(), message.getSenderId(), message.getSenderName(), message.getBody(), message.getSentAt());
  }
}
