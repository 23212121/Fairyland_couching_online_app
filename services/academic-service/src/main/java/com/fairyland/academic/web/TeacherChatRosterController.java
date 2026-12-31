package com.fairyland.academic.web;

import com.fairyland.academic.service.TeacherChatRosterService;
import com.fairyland.academic.service.TeacherChatRosterService.Photo;
import com.fairyland.common.dto.InternalDtos.ChatAllowed;
import com.fairyland.common.dto.InternalDtos.ChatPeople;
import com.fairyland.web.CurrentUsers;
import com.fairyland.web.FileResponses;
import jakarta.servlet.http.HttpServletRequest;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

@RestController
public class TeacherChatRosterController {
  private final TeacherChatRosterService roster;

  @Autowired
  public TeacherChatRosterController(TeacherChatRosterService roster) {
    this.roster = roster;
  }

  @GetMapping("/internal/chat/teachers/{id}/students")
  ChatPeople teacherStudents(@PathVariable UUID id) {
    return new ChatPeople(roster.studentsForTeacher(id));
  }

  @GetMapping("/internal/chat/students/{id}/teachers")
  ChatPeople studentTeachers(@PathVariable UUID id) {
    return new ChatPeople(roster.teachersForStudent(id));
  }

  @GetMapping("/internal/chat/allowed")
  ChatAllowed allowed(@RequestParam UUID teacherId, @RequestParam UUID studentId) {
    return new ChatAllowed(roster.allowed(teacherId, studentId));
  }

  @GetMapping("/api/portal/chat-photo/{userId}")
  ResponseEntity<StreamingResponseBody> photo(@PathVariable UUID userId, HttpServletRequest request) {
    Photo photo = roster.photo(CurrentUsers.require(request), userId);
    return FileResponses.inline(photo.contentType(), photo.stream());
  }
}
