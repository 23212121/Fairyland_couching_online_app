package com.fairyland.academic.web;

import com.fairyland.academic.dto.CatalogDtos.LessonView;
import com.fairyland.academic.dto.CourseManagementDtos.CourseChapterSummary;
import com.fairyland.academic.dto.CourseManagementDtos.CourseManagementCard;
import com.fairyland.academic.dto.CourseManagementDtos.CourseOverview;
import com.fairyland.academic.dto.CourseManagementDtos.CourseStatistics;
import com.fairyland.academic.dto.CourseManagementDtos.CourseStudentRow;
import com.fairyland.academic.dto.CourseManagementDtos.CourseTeacherRow;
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
@RequestMapping("/api/courses")
public class CourseManagementController {
  private final CourseManagementService management;

  public CourseManagementController(CourseManagementService management) {
    this.management = management;
  }

  @GetMapping("/management")
  public List<CourseManagementCard> list(HttpServletRequest request) {
    return management.listCourses(CurrentUsers.require(request));
  }

  @GetMapping("/{courseId}/overview")
  public CourseOverview overview(@PathVariable UUID courseId, HttpServletRequest request) {
    return management.overview(CurrentUsers.require(request), courseId);
  }

  @GetMapping("/{courseId}/statistics")
  public CourseStatistics statistics(@PathVariable UUID courseId, HttpServletRequest request) {
    return management.statistics(CurrentUsers.require(request), courseId);
  }

  @GetMapping("/{courseId}/teachers")
  public List<CourseTeacherRow> teachers(@PathVariable UUID courseId, HttpServletRequest request) {
    return management.assignedTeachers(CurrentUsers.require(request), courseId);
  }

  @GetMapping("/{courseId}/students")
  public List<CourseStudentRow> students(@PathVariable UUID courseId, HttpServletRequest request) {
    return management.students(CurrentUsers.require(request), courseId);
  }

  @GetMapping("/{courseId}/chapters")
  public List<CourseChapterSummary> chapters(@PathVariable UUID courseId, HttpServletRequest request) {
    return management.chapters(CurrentUsers.require(request), courseId);
  }
}