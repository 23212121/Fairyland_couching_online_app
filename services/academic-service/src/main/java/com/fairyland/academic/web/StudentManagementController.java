package com.fairyland.academic.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.dto.StudentManagementDtos.FilterOptions;
import com.fairyland.academic.dto.StudentManagementDtos.PageResult;
import com.fairyland.academic.dto.StudentManagementDtos.Summary;
import com.fairyland.academic.service.StudentManagementService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school/students/manage")
public class StudentManagementController {
  private final StudentManagementService management;

  @Autowired
  public StudentManagementController(StudentManagementService management) {
    this.management = management;
  }

  @GetMapping("/summary")
  public Summary summary(HttpServletRequest request) {
    return management.summary(CurrentUsers.require(request));
  }

  @GetMapping("/filters")
  public FilterOptions filters(HttpServletRequest request) {
    return management.filterOptions(CurrentUsers.require(request));
  }

  @GetMapping
  public PageResult search(
      HttpServletRequest request,
      @RequestParam(required = false) String q,
      @RequestParam(required = false) String academicSession,
      @RequestParam(required = false) String className,
      @RequestParam(required = false) String section,
      @RequestParam(required = false) String feeStatus,
      @RequestParam(required = false) String enrollmentStatus,
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "20") int size) {
    return management.search(
        CurrentUsers.require(request),
        q,
        academicSession,
        className,
        section,
        feeStatus,
        enrollmentStatus,
        page,
        size);
  }
}
