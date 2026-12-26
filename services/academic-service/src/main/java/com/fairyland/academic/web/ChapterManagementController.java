package com.fairyland.academic.web;

import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.service.CourseManagementService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/chapters")
public class ChapterManagementController {
  private final CourseManagementService management;

  public ChapterManagementController(CourseManagementService management) {
    this.management = management;
  }

  @GetMapping("/{chapterId}/videos")
  public List<LessonView> videos(@PathVariable UUID chapterId, HttpServletRequest request) {
    return management.chapterVideos(CurrentUsers.require(request), chapterId);
  }
}