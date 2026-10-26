package com.fairyland.academic.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.dto.SchoolDtos.DashboardView;
import com.fairyland.academic.dto.SchoolDtos.AdmissionRequest;
import com.fairyland.academic.dto.SchoolDtos.AdmissionView;
import com.fairyland.academic.dto.SchoolDtos.AttendanceRequest;
import com.fairyland.academic.dto.SchoolDtos.AttendanceView;
import com.fairyland.academic.dto.SchoolDtos.ClassRequest;
import com.fairyland.academic.dto.SchoolDtos.ClassView;
import com.fairyland.academic.dto.SchoolDtos.FeeView;
import com.fairyland.academic.dto.SchoolDtos.MoneyRequest;
import com.fairyland.academic.dto.SchoolDtos.LinkTeacherUserRequest;
import com.fairyland.academic.dto.SchoolDtos.OnboardRequest;
import com.fairyland.academic.dto.SchoolDtos.OnboardView;
import com.fairyland.academic.dto.SchoolDtos.PerformanceRequest;
import com.fairyland.academic.dto.SchoolDtos.PerformanceView;
import com.fairyland.academic.dto.SchoolDtos.PeriodRequest;
import com.fairyland.academic.dto.SchoolDtos.RightRequest;
import com.fairyland.academic.dto.SchoolDtos.RightView;
import com.fairyland.academic.dto.SchoolDtos.PeriodView;
import com.fairyland.academic.dto.SchoolDtos.SalaryView;
import com.fairyland.academic.dto.SchoolDtos.StudentClassAssignmentView;
import com.fairyland.academic.dto.SchoolDtos.SubjectRequest;
import com.fairyland.academic.dto.SchoolDtos.SubjectView;
import com.fairyland.academic.service.SchoolDashboardService;
import com.fairyland.academic.service.SchoolService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/school")
public class SchoolController {
  private final SchoolService school;
  private final SchoolDashboardService dashboard;

  @Autowired
  public SchoolController(SchoolService school, SchoolDashboardService dashboard) {
    this.school = school;
    this.dashboard = dashboard;
  }

  @GetMapping("/dashboard")
  public DashboardView dashboard(
      @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
      HttpServletRequest request) {
    return dashboard.dashboard(CurrentUsers.require(request), date);
  }

  @GetMapping("/teachers/{id}/subjects")
  public List<SubjectView> subjects(@PathVariable UUID id, HttpServletRequest request) {
    return school.subjects(CurrentUsers.require(request), id);
  }

  @PostMapping("/teachers/{id}/subjects")
  @ResponseStatus(HttpStatus.CREATED)
  public SubjectView addSubject(@PathVariable UUID id, @Valid @RequestBody SubjectRequest body, HttpServletRequest request) {
    return school.addSubject(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/subjects/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deleteSubject(@PathVariable UUID id, HttpServletRequest request) {
    school.deleteSubject(CurrentUsers.require(request), id);
  }

  @GetMapping("/periods")
  public List<PeriodView> allPeriods(HttpServletRequest request) {
    return school.allPeriods(CurrentUsers.require(request));
  }

  @GetMapping("/teachers/{id}/periods")
  public List<PeriodView> periods(@PathVariable UUID id, HttpServletRequest request) {
    return school.periods(CurrentUsers.require(request), id);
  }

  @PostMapping("/teachers/{id}/periods")
  @ResponseStatus(HttpStatus.CREATED)
  public PeriodView addPeriod(@PathVariable UUID id, @Valid @RequestBody PeriodRequest body, HttpServletRequest request) {
    return school.addPeriod(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/periods/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void deletePeriod(@PathVariable UUID id, HttpServletRequest request) {
    school.deletePeriod(CurrentUsers.require(request), id);
  }

  @GetMapping("/people/{id}/attendance")
  public List<AttendanceView> attendance(@PathVariable UUID id, HttpServletRequest request) {
    return school.attendance(CurrentUsers.require(request), id);
  }

  @PostMapping("/people/{id}/attendance")
  public AttendanceView markAttendance(@PathVariable UUID id, @Valid @RequestBody AttendanceRequest body, HttpServletRequest request) {
    return school.markAttendance(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/people/{id}/performance")
  public List<PerformanceView> performance(@PathVariable UUID id, HttpServletRequest request) {
    return school.performance(CurrentUsers.require(request), id);
  }

  @PostMapping("/people/{id}/performance")
  @ResponseStatus(HttpStatus.CREATED)
  public PerformanceView addPerformance(@PathVariable UUID id, @Valid @RequestBody PerformanceRequest body, HttpServletRequest request) {
    return school.addPerformance(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/people/{id}/salary")
  public List<SalaryView> salary(@PathVariable UUID id, HttpServletRequest request) {
    return school.salary(CurrentUsers.require(request), id);
  }

  @PostMapping("/people/{id}/salary")
  public SalaryView saveSalary(@PathVariable UUID id, @Valid @RequestBody MoneyRequest body, HttpServletRequest request) {
    return school.saveSalary(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/classes")
  public List<StudentClassAssignmentView> studentClasses(HttpServletRequest request) {
    return school.listStudentClasses(CurrentUsers.require(request));
  }

  @GetMapping("/students/{id}/class")
  public ResponseEntity<ClassView> studentClass(@PathVariable UUID id, HttpServletRequest request) {
    ClassView view = school.studentClass(CurrentUsers.require(request), id);
    return view == null ? ResponseEntity.noContent().build() : ResponseEntity.ok(view);
  }

  @PutMapping("/students/{id}/class")
  public ClassView saveStudentClass(@PathVariable UUID id, @Valid @RequestBody ClassRequest body, HttpServletRequest request) {
    return school.saveStudentClass(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/students/{id}/fees")
  public List<FeeView> fees(@PathVariable UUID id, HttpServletRequest request) {
    return school.fees(CurrentUsers.require(request), id);
  }

  @PostMapping("/students/{id}/fees")
  public FeeView saveFee(@PathVariable UUID id, @Valid @RequestBody MoneyRequest body, HttpServletRequest request) {
    return school.saveFee(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/onboarding")
  public List<OnboardView> onboarding(HttpServletRequest request) {
    return school.onboarding(CurrentUsers.require(request));
  }

  @PostMapping("/onboarding")
  @ResponseStatus(HttpStatus.CREATED)
  public OnboardView addOnboarding(@Valid @RequestBody OnboardRequest body, HttpServletRequest request) {
    return school.addOnboarding(CurrentUsers.require(request), body);
  }

  @PutMapping("/onboarding/{id}")
  public OnboardView updateOnboarding(@PathVariable UUID id, @Valid @RequestBody OnboardRequest body, HttpServletRequest request) {
    return school.updateOnboarding(CurrentUsers.require(request), id, body);
  }

  @PutMapping("/onboarding/{id}/user-link")
  public OnboardView linkTeacherUser(@PathVariable UUID id, @Valid @RequestBody LinkTeacherUserRequest body, HttpServletRequest request) {
    return school.linkTeacherUser(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/admissions")
  public List<AdmissionView> admissions(HttpServletRequest request) {
    return school.admissions(CurrentUsers.require(request));
  }

  @PostMapping("/admissions")
  @ResponseStatus(HttpStatus.CREATED)
  public AdmissionView addAdmission(@Valid @RequestBody AdmissionRequest body, HttpServletRequest request) {
    return school.addAdmission(CurrentUsers.require(request), body);
  }

  @GetMapping("/rights")
  public List<RightView> rights(HttpServletRequest request) {
    return school.rights(CurrentUsers.require(request));
  }

  @PutMapping("/rights/{menuKey}")
  public RightView assignRight(@PathVariable String menuKey, @Valid @RequestBody RightRequest body, HttpServletRequest request) {
    return school.assignRight(CurrentUsers.require(request), menuKey, body);
  }
}
