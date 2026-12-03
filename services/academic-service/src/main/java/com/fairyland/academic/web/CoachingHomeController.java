package com.fairyland.academic.web;

import com.fairyland.academic.dto.AcademicDtos.CoachingHomeResponse;
import com.fairyland.academic.service.CoachingHomeService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class CoachingHomeController {
  private final CoachingHomeService coaching;

  @Autowired
  public CoachingHomeController(CoachingHomeService coaching) {
    this.coaching = coaching;
  }

  @GetMapping("/api/portal/home")
  CoachingHomeResponse home(HttpServletRequest request) {
    return coaching.home(CurrentUsers.require(request));
  }
}
