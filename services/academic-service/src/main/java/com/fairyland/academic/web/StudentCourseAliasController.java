package com.fairyland.academic.web;

import com.fairyland.academic.dto.CatalogDtos.CatalogCourseCard;
import com.fairyland.academic.dto.CatalogDtos.CatalogCourseDetail;
import com.fairyland.academic.service.CatalogService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class StudentCourseAliasController {
  private final CatalogService catalog;

  public StudentCourseAliasController(CatalogService catalog) {
    this.catalog = catalog;
  }

  @GetMapping("/api/student/my-courses")
  public List<CatalogCourseCard> myCourses(HttpServletRequest request) {
    return catalog.myLearning(CurrentUsers.require(request));
  }

  @GetMapping("/api/student/courses/search")
  public List<CatalogCourseCard> search(
      @RequestParam(required = false) UUID subjectId,
      @RequestParam(required = false) String q,
      HttpServletRequest request) {
    return catalog.explore(CurrentUsers.require(request), subjectId, q);
  }

  @GetMapping("/api/student/courses/{id}")
  public CatalogCourseDetail course(@PathVariable UUID id, HttpServletRequest request) {
    return catalog.courseDetail(CurrentUsers.require(request), id);
  }
}
