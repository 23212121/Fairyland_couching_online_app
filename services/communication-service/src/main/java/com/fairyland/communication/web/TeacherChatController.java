package com.fairyland.communication.web;

import com.fairyland.communication.service.TeacherChatService;
import com.fairyland.communication.service.TeacherChatService.MessageView;
import com.fairyland.communication.service.TeacherChatService.PersonView;
import com.fairyland.communication.service.TeacherChatService.UnreadView;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class TeacherChatController {
  private final TeacherChatService chat;

  @Autowired
  public TeacherChatController(TeacherChatService chat) {
    this.chat = chat;
  }

  @GetMapping("/api/teacher-chat/roster")
  public List<PersonView> roster(HttpServletRequest request) {
    return chat.roster(CurrentUsers.require(request));
  }

  @GetMapping("/api/teacher-chat/unread")
  public UnreadView unread(HttpServletRequest request) {
    return chat.unread(CurrentUsers.require(request));
  }

  @GetMapping("/api/teacher-chat/messages")
  public List<MessageView> messages(@RequestParam UUID withUserId, HttpServletRequest request) {
    return chat.open(CurrentUsers.require(request), withUserId);
  }

  @PostMapping("/api/teacher-chat/messages")
  public MessageView post(@Valid @RequestBody DirectPost body, HttpServletRequest request) {
    return chat.post(CurrentUsers.require(request), body.withUserId(), body.body());
  }

  @PostMapping("/api/teacher-chat/read")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void read(@Valid @RequestBody DirectRead body, HttpServletRequest request) {
    chat.markRead(CurrentUsers.require(request), body.withUserId());
  }

  public record DirectPost(@NotNull UUID withUserId, @NotBlank String body) {}

  public record DirectRead(@NotNull UUID withUserId) {}
}
