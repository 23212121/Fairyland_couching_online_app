package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SectionSubjectTeacher;
import com.fairyland.academic.domain.TeacherOnboarding;
import com.fairyland.academic.domain.TeacherSubject;
import com.fairyland.academic.dto.ClassCatalogDtos.PagedTeacherRoster;
import com.fairyland.academic.dto.ClassCatalogDtos.ScheduleConflictCheck;
import com.fairyland.academic.dto.ClassCatalogDtos.ScheduleConflictResult;
import com.fairyland.academic.dto.ClassCatalogDtos.TeacherRosterRow;
import com.fairyland.academic.dto.ClassCatalogDtos.TeacherRosterStats;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SectionSubjectTeacherRepository;
import com.fairyland.academic.repo.TeacherOnboardingRepository;
import com.fairyland.academic.repo.TeacherSubjectRepository;
import com.fairyland.common.Role;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

@Service
public class ClassTeacherRosterService {
  private static final DateTimeFormatter CLOCK = DateTimeFormatter.ofPattern("HH:mm");

  private final IdentityClient identity;
  private final ClassPeriodRepository periods;
  private final TeacherSubjectRepository teacherSubjects;
  private final TeacherOnboardingRepository onboarding;
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository gradeSubjects;
  private final SectionSubjectTeacherRepository sectionSubjectTeachers;

  @Autowired
  public ClassTeacherRosterService(
      IdentityClient identity,
      ClassPeriodRepository periods,
      TeacherSubjectRepository teacherSubjects,
      TeacherOnboardingRepository onboarding,
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository gradeSubjects,
      SectionSubjectTeacherRepository sectionSubjectTeachers) {
    this.identity = identity;
    this.periods = periods;
    this.teacherSubjects = teacherSubjects;
    this.onboarding = onboarding;
    this.classes = classes;
    this.sections = sections;
    this.gradeSubjects = gradeSubjects;
    this.sectionSubjectTeachers = sectionSubjectTeachers;
  }

  public PagedTeacherRoster roster(
      AuthenticatedUser user,
      String q,
      UUID classId,
      UUID sectionId,
      String subject,
      String timeSlot,
      String availability,
      String assignmentStatus,
      String tile,
      String sort,
      String sortDir,
      int page,
      int size) {
    AccessGuard.requireTeacherOrAdmin(user);
    int safeSize = Math.min(Math.max(size, 1), 100);
    int safePage = Math.max(page, 0);

    Map<UUID, SchoolGradeClass> classById = new HashMap<>();
    for (SchoolGradeClass row : classes.findAllByOrderByAcademicYearDescNameAsc()) {
      classById.put(row.getId(), row);
    }
    Map<UUID, SchoolGradeSection> sectionById = new HashMap<>();
    for (SchoolGradeSection row : sections.findAll()) {
      sectionById.put(row.getId(), row);
    }
    Map<UUID, String> subjectNameById = gradeSubjects.findAll().stream()
        .collect(Collectors.toMap(SchoolGradeSubject::getId, SchoolGradeSubject::getSubjectName, (a, b) -> a));

    List<ClassPeriod> allPeriods = periods.findAll();
    Map<UUID, List<ClassPeriod>> periodsByTeacher = allPeriods.stream()
        .collect(Collectors.groupingBy(ClassPeriod::getTeacherId));

    List<TeacherRosterRow> rows = new ArrayList<>();
    for (UserInfo teacher : identity.byRole(Role.TEACHER)) {
      UUID tid = teacher.id();
      TeacherOnboarding profile = onboarding.findByUserId(tid).orElse(null);
      List<TeacherSubject> subs = teacherSubjects.findByTeacherIdOrderBySubjectNameAsc(tid);
      String primarySubject = subs.isEmpty() ? "—" : subs.get(0).getSubjectName();

      Set<String> classSectionLabels = new LinkedHashSet<>();
      int assignmentCount = 0;
      for (SchoolGradeSection sec : sectionById.values()) {
        if (classId != null && !sec.getClassId().equals(classId)) continue;
        if (sectionId != null && !sec.getId().equals(sectionId)) continue;
        SchoolGradeClass grade = classById.get(sec.getClassId());
        if (grade == null) continue;
        String label = grade.getName() + "-" + sec.getName();
        if (tid.equals(sec.getClassTeacherId())) {
          classSectionLabels.add(label);
          assignmentCount++;
        }
      }
      for (SectionSubjectTeacher link : sectionSubjectTeachers.findAll()) {
        if (!link.getTeacherId().equals(tid)) continue;
        SchoolGradeSection sec = sectionById.get(link.getSectionId());
        if (sec == null) continue;
        if (classId != null && !sec.getClassId().equals(classId)) continue;
        if (sectionId != null && !sec.getId().equals(sectionId)) continue;
        SchoolGradeClass grade = classById.get(sec.getClassId());
        if (grade == null) continue;
        classSectionLabels.add(grade.getName() + "-" + sec.getName());
        String subName = subjectNameById.getOrDefault(link.getSubjectId(), "");
        if (!subName.isBlank() && primarySubject.equals("—")) {
          primarySubject = subName;
        }
        assignmentCount++;
      }

      List<ClassPeriod> teacherPeriods = periodsByTeacher.getOrDefault(tid, List.of());
      boolean hasConflict = hasScheduleConflict(teacherPeriods);
      String timing = summarizeTiming(teacherPeriods);
      String days = teacherPeriods.isEmpty() ? "—" : "Mon–Fri";
      String assignStatus = resolveAssignmentStatus(classSectionLabels.size(), teacherPeriods.size());
      String avail = resolveAvailability(hasConflict, teacherPeriods.size(), assignStatus);

      String teacherCode = profile == null
          ? tid.toString().substring(0, 8).toUpperCase()
          : (profile.getTeacherCode() != null ? profile.getTeacherCode() : profile.getId().toString().substring(0, 8));
      String qualification = profile == null ? "—" : profile.getQualification();

      rows.add(new TeacherRosterRow(
          tid,
          label(teacher),
          teacher.email(),
          teacherCode,
          primarySubject,
          classSectionLabels.isEmpty() ? "—" : String.join(", ", classSectionLabels),
          classSectionLabels.size(),
          days,
          timing,
          avail,
          assignStatus,
          hasConflict,
          qualification));
    }

    String query = q == null ? "" : q.trim().toLowerCase(Locale.ROOT);
    String subjectFilter = subject == null ? "" : subject.trim().toLowerCase(Locale.ROOT);
    String timeFilter = timeSlot == null ? "" : timeSlot.trim();
    String availFilter = normalizeFilter(availability);
    String assignFilter = normalizeFilter(assignmentStatus);
    String tileFilter = tile == null ? null : tile.trim().toUpperCase(Locale.ROOT);

    List<TeacherRosterRow> filtered = rows.stream()
        .filter(row -> query.isEmpty() || matchesQuery(row, query))
        .filter(row -> subjectFilter.isEmpty()
            || row.primarySubject().toLowerCase(Locale.ROOT).contains(subjectFilter))
        .filter(row -> timeFilter.isEmpty() || row.classTiming().contains(timeFilter))
        .filter(row -> availFilter == null || row.availability().equalsIgnoreCase(availFilter))
        .filter(row -> assignFilter == null || row.assignmentStatus().equalsIgnoreCase(assignFilter))
        .filter(row -> matchesTile(row, tileFilter))
        .sorted(buildComparator(sort, sortDir))
        .toList();

    TeacherRosterStats stats = new TeacherRosterStats(
        rows.size(),
        (int) rows.stream().filter(r -> !"UNASSIGNED".equals(r.assignmentStatus())).count(),
        (int) rows.stream().filter(r -> "AVAILABLE".equals(r.availability()) && !r.hasConflict()).count(),
        (int) rows.stream().filter(TeacherRosterRow::hasConflict).count());

    long total = filtered.size();
    int totalPages = safeSize == 0 ? 0 : (int) Math.ceil((double) total / safeSize);
    int from = Math.min(safePage * safeSize, filtered.size());
    int to = Math.min(from + safeSize, filtered.size());
    List<TeacherRosterRow> pageRows = filtered.subList(from, to);

    return new PagedTeacherRoster(stats, pageRows, safePage, safeSize, total, totalPages);
  }

  public ScheduleConflictResult checkSchedule(AuthenticatedUser user, ScheduleConflictCheck body) {
    AccessGuard.requireAdmin(user);
    List<ClassPeriod> existing = periods.findByTeacherIdOrderByStartTimeAsc(body.teacherId());
    LocalTime start = LocalTime.parse(body.startTime(), CLOCK);
    LocalTime end = LocalTime.parse(body.endTime(), CLOCK);
    for (ClassPeriod row : existing) {
      if (body.excludePeriodId() != null && body.excludePeriodId().equals(row.getId())) continue;
      if (overlaps(start, end, LocalTime.parse(row.getStartTime(), CLOCK), LocalTime.parse(row.getEndTime(), CLOCK))) {
        return new ScheduleConflictResult(
            true,
            "Teacher already has a class in this time slot",
            row.getClassName() + " · " + row.getSubjectName(),
            row.getStartTime() + " – " + row.getEndTime());
      }
    }
    return new ScheduleConflictResult(false, "No conflict", null, null);
  }

  private static boolean matchesTile(TeacherRosterRow row, String tileFilter) {
    if (tileFilter == null || tileFilter.isBlank() || "ALL".equals(tileFilter)) return true;
    return switch (tileFilter) {
      case "ASSIGNED" -> !"UNASSIGNED".equals(row.assignmentStatus());
      case "AVAILABLE" -> "AVAILABLE".equals(row.availability()) && !row.hasConflict();
      case "CONFLICT" -> row.hasConflict();
      default -> true;
    };
  }

  private static boolean matchesQuery(TeacherRosterRow row, String query) {
    return row.fullName().toLowerCase(Locale.ROOT).contains(query)
        || row.teacherCode().toLowerCase(Locale.ROOT).contains(query)
        || row.primarySubject().toLowerCase(Locale.ROOT).contains(query)
        || row.classSections().toLowerCase(Locale.ROOT).contains(query)
        || (row.email() != null && row.email().toLowerCase(Locale.ROOT).contains(query))
        || row.teacherUserId().toString().toLowerCase(Locale.ROOT).contains(query);
  }

  private static String normalizeFilter(String value) {
    if (value == null || value.isBlank()) return null;
    return value.trim().toUpperCase(Locale.ROOT);
  }

  private static String resolveAssignmentStatus(int sectionAssignments, int periodCount) {
    if (sectionAssignments == 0 && periodCount == 0) return "UNASSIGNED";
    if (periodCount == 0 && sectionAssignments > 0) return "PARTIALLY_ASSIGNED";
    if (sectionAssignments > 0 && periodCount > 0) return "ASSIGNED";
    if (periodCount > 0) return "PARTIALLY_ASSIGNED";
    return "UNASSIGNED";
  }

  private static String resolveAvailability(boolean conflict, int periodCount, String assignmentStatus) {
    if (conflict) return "BUSY";
    if ("UNASSIGNED".equals(assignmentStatus) && periodCount == 0) return "AVAILABLE";
    if (periodCount >= 6) return "BUSY";
    return periodCount == 0 ? "AVAILABLE" : "BUSY";
  }

  private static String summarizeTiming(List<ClassPeriod> teacherPeriods) {
    if (teacherPeriods.isEmpty()) return "—";
    ClassPeriod first = teacherPeriods.stream()
        .min(Comparator.comparing(ClassPeriod::getStartTime))
        .orElse(teacherPeriods.get(0));
    ClassPeriod last = teacherPeriods.stream()
        .max(Comparator.comparing(ClassPeriod::getEndTime))
        .orElse(first);
    if (teacherPeriods.size() == 1) {
      return first.getStartTime() + " – " + first.getEndTime();
    }
    return first.getStartTime() + " – " + last.getEndTime() + " (" + teacherPeriods.size() + " slots)";
  }

  private static boolean hasScheduleConflict(List<ClassPeriod> teacherPeriods) {
    for (int i = 0; i < teacherPeriods.size(); i++) {
      ClassPeriod a = teacherPeriods.get(i);
      LocalTime a1 = LocalTime.parse(a.getStartTime(), CLOCK);
      LocalTime a2 = LocalTime.parse(a.getEndTime(), CLOCK);
      for (int j = i + 1; j < teacherPeriods.size(); j++) {
        ClassPeriod b = teacherPeriods.get(j);
        LocalTime b1 = LocalTime.parse(b.getStartTime(), CLOCK);
        LocalTime b2 = LocalTime.parse(b.getEndTime(), CLOCK);
        if (overlaps(a1, a2, b1, b2)) return true;
      }
    }
    return false;
  }

  private static boolean overlaps(LocalTime s1, LocalTime e1, LocalTime s2, LocalTime e2) {
    return s1.isBefore(e2) && s2.isBefore(e1);
  }

  private static Comparator<TeacherRosterRow> buildComparator(String sort, String sortDir) {
    Comparator<TeacherRosterRow> cmp = switch (sort == null ? "name" : sort.toLowerCase(Locale.ROOT)) {
      case "id", "teacherid" -> Comparator.comparing(TeacherRosterRow::teacherCode, String.CASE_INSENSITIVE_ORDER);
      case "class" -> Comparator.comparing(TeacherRosterRow::classSections, String.CASE_INSENSITIVE_ORDER);
      case "subject" -> Comparator.comparing(TeacherRosterRow::primarySubject, String.CASE_INSENSITIVE_ORDER);
      case "timing", "time" -> Comparator.comparing(TeacherRosterRow::classTiming, String.CASE_INSENSITIVE_ORDER);
      default -> Comparator.comparing(TeacherRosterRow::fullName, String.CASE_INSENSITIVE_ORDER);
    };
    if ("desc".equalsIgnoreCase(sortDir)) {
      return cmp.reversed();
    }
    return cmp;
  }

  private static String label(UserInfo user) {
    if (user.fullName() != null && !user.fullName().isBlank()) return user.fullName();
    return user.email();
  }
}
