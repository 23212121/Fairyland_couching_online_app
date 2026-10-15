package com.fairyland.communication.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.communication.service.ChatService;
import com.fairyland.communication.service.ChatService.MessageView;
import com.fairyland.communication.service.ChatService.NotificationView;
import com.fairyland.communication.service.SupportChatService;
import com.fairyland.communication.service.SupportChatService.SupportView;
import com.fairyland.communication.service.SupportChatService.ThreadView;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class CommunicationController {
  private final ChatService chat;
  private final SupportChatService support;

  @Autowired
  public CommunicationController(ChatService chat, SupportChatService support) {
    this.chat = chat;
    this.support = support;
  }

  @GetMapping("/api/chat/{courseId}/messages")
  public List<MessageView> messages(@PathVariable UUID courseId, HttpServletRequest request) {
    return chat.history(CurrentUsers.require(request), courseId);
  }

  @PostMapping("/api/chat/{courseId}/messages")
  public MessageView post(@PathVariable UUID courseId, @Valid @RequestBody PostMessage body, HttpServletRequest request) {
    return chat.post(CurrentUsers.require(request), courseId, body.body());
  }

  @GetMapping("/api/notifications")
  public List<NotificationView> notifications(@RequestParam(required = false) UUID userId, HttpServletRequest request) {
    return chat.notices(CurrentUsers.require(request), userId);
  }

  @PostMapping("/api/notifications/{id}/read")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void read(@PathVariable UUID id, HttpServletRequest request) {
    chat.markRead(CurrentUsers.require(request), id);
  }

  @GetMapping("/api/support/inbox")
  public List<ThreadView> inbox(HttpServletRequest request) {
    return support.inbox(CurrentUsers.require(request));
  }

  @GetMapping("/api/support/messages")
  public List<SupportView> supportMessages(
      @RequestParam(required = false) UUID userId,
      @RequestParam(defaultValue = "false") boolean direct,
      HttpServletRequest request) {
    return support.history(CurrentUsers.require(request), userId, direct);
  }

  @PostMapping("/api/support/messages")
  public SupportView supportPost(@Valid @RequestBody SupportPost body, HttpServletRequest request) {
    return support.post(CurrentUsers.require(request), body.userId(), body.body(), body.ownerName(), Boolean.TRUE.equals(body.direct()));
  }

  public record PostMessage(@NotBlank String body) {}

  public record SupportPost(@NotBlank String body, UUID userId, String ownerName, Boolean direct) {}
}
