package com.fairyland.academic.service;

import com.fairyland.academic.domain.ClassPeriod;
import com.fairyland.academic.domain.SchoolGradeClass;
import com.fairyland.academic.domain.SchoolGradeSection;
import com.fairyland.academic.domain.SchoolGradeSubject;
import com.fairyland.academic.domain.SchoolGradeSubjectChapter;
import com.fairyland.academic.domain.SchoolSubjectMaster;
import com.fairyland.academic.domain.SectionEnrollment;
import com.fairyland.academic.domain.SectionSubjectTeacher;
import com.fairyland.academic.domain.SectionTeacher;
import com.fairyland.academic.domain.StudentRecord;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignSubjectTeacherRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.ClassEnrollmentRow;
import com.fairyland.academic.dto.ClassCatalogDtos.ClassStudentBar;
import com.fairyland.academic.dto.ClassCatalogDtos.CopyClassRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.DashboardView;
import com.fairyland.academic.dto.ClassCatalogDtos.PagedClassEnrollments;
import com.fairyland.academic.dto.ClassCatalogDtos.EnrollStudentRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.EnrollmentView;
import com.fairyland.academic.dto.ClassCatalogDtos.GradeClassRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.GradeClassView;
import com.fairyland.academic.dto.ClassCatalogDtos.IncompleteAssignmentRow;
import com.fairyland.academic.dto.ClassCatalogDtos.RecentClassRow;
import com.fairyland.academic.dto.ClassCatalogDtos.SectionRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SectionView;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.BatchSubjectLine;
import com.fairyland.academic.dto.ClassCatalogDtos.MyBatchView;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectTeacherLine;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignBatchMembersRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignBatchMembersResponse;
import com.fairyland.academic.dto.ClassCatalogDtos.BatchAssignmentView;
import com.fairyland.academic.dto.ClassCatalogDtos.AssignStudentSubjectsRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectChapterView;
import com.fairyland.academic.dto.ClassCatalogDtos.SubjectView;
import com.fairyland.academic.dto.ClassCatalogDtos.TeacherOption;
import com.fairyland.academic.domain.StudentSubjectLink;
import com.fairyland.academic.repo.StudentSubjectLinkRepository;
import com.fairyland.common.dto.InternalDtos.GradeSubjectInfo;
import com.fairyland.academic.dto.ClassCatalogDtos.PromoteStudentRequest;
import com.fairyland.academic.dto.ClassCatalogDtos.TransferStudentRequest;
import com.fairyland.academic.repo.StudentEnrollmentRepository;
import com.fairyland.academic.repo.ClassPeriodRepository;
import com.fairyland.academic.repo.SchoolExtraClassRepository;
import com.fairyland.academic.repo.SchoolGradeClassRepository;
import com.fairyland.academic.repo.SchoolGradeSectionRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectChapterRepository;
import com.fairyland.academic.repo.SchoolGradeSubjectRepository;
import com.fairyland.academic.repo.SchoolSubjectMasterRepository;
import com.fairyland.academic.repo.SectionEnrollmentRepository;
import com.fairyland.academic.repo.SectionSubjectTeacherRepository;
import com.fairyland.academic.repo.SectionTeacherRepository;
import com.fairyland.academic.repo.StudentRecordRepository;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ClassCatalogService {
  private final SchoolGradeClassRepository classes;
  private final SchoolGradeSectionRepository sections;
  private final SchoolGradeSubjectRepository subjects;
  private final SchoolSubjectMasterRepository subjectMasters;
  private final SectionEnrollmentRepository enrollments;
  private final SectionSubjectTeacherRepository subjectTeachers;
  private final SectionTeacherRepository sectionTeachers;
  private final StudentRecordRepository studentRecords;
  private final StudentEnrollmentRepository studentEnrollments;
  private final SchoolExtraClassRepository extraClasses;
  private final ClassPeriodRepository periods;
  private final IdentityClient identity;
  private final SubjectPublicIdService subjectIdentity;
  private final StudentSubjectLinkRepository studentSubjectLinks;
  private final SchoolGradeSubjectChapterRepository subjectChapters;

  @Autowired
  public ClassCatalogService(
      SchoolGradeClassRepository classes,
      SchoolGradeSectionRepository sections,
      SchoolGradeSubjectRepository subjects,
      SchoolSubjectMasterRepository subjectMasters,
      SectionEnrollmentRepository enrollments,
      SectionSubjectTeacherRepository subjectTeachers,
      SectionTeacherRepository sectionTeachers,
      StudentRecordRepository studentRecords,
      StudentEnrollmentRepository studentEnrollments,
      SchoolExtraClassRepository extraClasses,
      ClassPeriodRepository periods,
      IdentityClient identity,
      SubjectPublicIdService subjectIdentity,
      StudentSubjectLinkRepository studentSubjectLinks,
      SchoolGradeSubjectChapterRepository subjectChapters) {
    this.classes = classes;
    this.sections = sections;
    this.subjects = subjects;
    this.subjectMasters = subjectMasters;
    this.enrollments = enrollments;
    this.subjectTeachers = subjectTeachers;
    this.sectionTeachers = sectionTeachers;
    this.studentRecords = studentRecords;
    this.studentEnrollments = studentEnrollments;
    this.extraClasses = extraClasses;
    this.periods = periods;
    this.identity = identity;
    this.subjectIdentity = subjectIdentity;
    this.studentSubjectLinks = studentSubjectLinks;
    this.subjectChapters = subjectChapters;
  }

  public record TeacherAssignmentScope(
      boolean fullAccess, Set<UUID> classIds, Set<UUID> sectionIds, Set<UUID> subjectIds) {
    public static TeacherAssignmentScope all() {
      return new TeacherAssignmentScope(true, Set.of(), Set.of(), Set.of());
    }

    public boolean allowsClass(UUID id) {
      return fullAccess || (id != null && classIds.contains(id));
    }

    public boolean allowsSection(UUID id) {
      return fullAccess || (id != null && sectionIds.contains(id));
    }

    public boolean allowsSubject(UUID id) {
      return fullAccess || (id != null && subjectIds.contains(id));
    }
  }

  public TeacherAssignmentScope assignmentScope(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (user.role().isAdmin()) {
      return TeacherAssignmentScope.all();
    }
    Set<UUID> sectionIds = new HashSet<>();
    Set<UUID> classIds = new HashSet<>();
    Set<UUID> subjectIds = new HashSet<>();
    for (SchoolGradeSection section : sections.findByClassTeacherId(user.id())) {
      sectionIds.add(section.getId());
      classIds.add(section.getClassId());
    }
    List<ClassPeriod> myPeriods = periods.findByTeacherIdOrderByStartTimeAsc(user.id());
    boolean hasPeriodScope = !myPeriods.isEmpty();
    addPeriodAssignments(myPeriods, classIds, sectionIds, subjectIds);
    for (SectionSubjectTeacher link : subjectTeachers.findByTeacherId(user.id())) {
      if (hasPeriodScope && !sectionIds.contains(link.getSectionId())) {
        continue;
      }
      sectionIds.add(link.getSectionId());
      subjectIds.add(link.getSubjectId());
      sections.findById(link.getSectionId()).ifPresent(s -> classIds.add(s.getClassId()));
    }
    for (SectionTeacher link : sectionTeachers.findByTeacherId(user.id())) {
      sectionIds.add(link.getSectionId());
      sections.findById(link.getSectionId()).ifPresent(s -> classIds.add(s.getClassId()));
    }
    for (SchoolGradeSubject subject : subjects.findByDefaultTeacherId(user.id())) {
      if (hasPeriodScope && !classIds.contains(subject.getClassId())) {
        continue;
      }
      subjectIds.add(subject.getId());
      if (!hasPeriodScope) {
        classIds.add(subject.getClassId());
        for (SectionSubjectTeacher link : subjectTeachers.findBySubjectId(subject.getId())) {
          if (user.id().equals(link.getTeacherId())) {
            sectionIds.add(link.getSectionId());
          }
        }
      }
    }
    return new TeacherAssignmentScope(false, classIds, sectionIds, subjectIds);
  }

  public Set<UUID> assignedStudentUserIds(AuthenticatedUser user) {
    TeacherAssignmentScope scope = assignmentScope(user);
    if (scope.fullAccess()) {
      return null;
    }
    Set<UUID> ids = new HashSet<>();
    for (UUID sectionId : scope.sectionIds()) {
      enrollments.findBySectionIdAndStatus(sectionId, "ACTIVE").forEach(e -> ids.add(e.getStudentUserId()));
    }
    return ids;
  }

  private void requireAssignedClass(TeacherAssignmentScope scope, UUID classId) {
    if (!scope.allowsClass(classId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This class is not assigned to you");
    }
  }

  private void requireAssignedSection(TeacherAssignmentScope scope, UUID sectionId) {
    if (!scope.allowsSection(sectionId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This section is not assigned to you");
    }
  }

  private void requireAssignedSubject(TeacherAssignmentScope scope, UUID subjectId) {
    if (!scope.allowsSubject(subjectId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This subject is not assigned to you");
    }
  }

  public DashboardView dashboard(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    List<SchoolGradeClass> all = classes.findAllByOrderByAcademicYearDescNameAsc().stream()
        .filter(c -> !"ARCHIVED".equals(c.getStatus()))
        .filter(c -> scope.allowsClass(c.getId()))
        .toList();
    int totalStudents = 0;
    Set<UUID> teacherIds = new HashSet<>();
    int subjectCount = 0;
    List<ClassStudentBar> bars = new ArrayList<>();
    List<IncompleteAssignmentRow> incomplete = new ArrayList<>();
    for (SchoolGradeClass grade : all) {
      var gradeSections = sections.findByClassIdOrderByNameAsc(grade.getId()).stream()
          .filter(s -> scope.allowsSection(s.getId()))
          .toList();
      int classStudents = 0;
      for (SchoolGradeSection section : gradeSections) {
        int count = (int) enrollments.countBySectionIdAndStatus(section.getId(), "ACTIVE");
        classStudents += count;
        if (section.getClassTeacherId() == null) {
          incomplete.add(new IncompleteAssignmentRow(grade.getName(), section.getName(), "No class teacher"));
        } else {
          teacherIds.add(section.getClassTeacherId());
        }
        for (SectionSubjectTeacher link : subjectTeachers.findBySectionId(section.getId())) {
          teacherIds.add(link.getTeacherId());
        }
      }
      totalStudents += classStudents;
      subjectCount += (int) subjects.countByClassId(grade.getId());
      bars.add(new ClassStudentBar(grade.getName(), classStudents));
    }
    List<RecentClassRow> recent = all.stream()
        .sorted(Comparator.comparing(SchoolGradeClass::getUpdatedAt, Comparator.nullsLast(Comparator.reverseOrder())))
        .limit(5)
        .map(c -> new RecentClassRow(c.getId(), c.getName(), c.getAcademicYear(), c.getUpdatedAt()))
        .toList();
    return new DashboardView(
        all.size(),
        totalStudents,
        teacherIds.size(),
        subjectCount,
        bars,
        incomplete.stream().limit(10).toList(),
        recent);
  }

  public List<GradeClassView> listClasses(
      AuthenticatedUser user,
      String academicYear,
      String search,
      String status,
      boolean includeArchived) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    List<SchoolGradeClass> rows = academicYear == null || academicYear.isBlank()
        ? classes.findAllByOrderByAcademicYearDescNameAsc()
        : classes.findByAcademicYearOrderByNameAsc(academicYear.trim());
    String q = search == null ? "" : search.trim().toLowerCase();
    String statusFilter = status == null || status.isBlank() ? null : status.trim().toUpperCase();
    return rows.stream()
        .filter(c -> includeArchived || !"ARCHIVED".equals(c.getStatus()))
        .filter(c -> statusFilter == null || statusFilter.equals(c.getStatus()))
        .filter(c -> scope.allowsClass(c.getId()))
        .filter(c -> q.isEmpty()
            || c.getName().toLowerCase().contains(q)
            || c.getCode().toLowerCase().contains(q))
        .map(c -> classView(c, scope))
        .toList();
  }

  @Transactional
  public GradeClassView createClass(AuthenticatedUser user, GradeClassRequest body) {
    AccessGuard.requireAdmin(user);
    String year = clean(body.academicYear(), 16);
    String code = clean(body.code(), 32).toUpperCase();
    if (classes.findByAcademicYearAndCode(year, code).isPresent()) {
      throw new ApiException(HttpStatus.CONFLICT, "Class code already exists for this academic year");
    }
    SchoolGradeClass row = new SchoolGradeClass();
    row.setAcademicYear(year);
    row.setName(clean(body.name(), 120));
    row.setCode(code);
    row.setDescription(blankToNull(body.description()));
    row.setMaxStudents(body.maxStudents());
    row.setStatus(normalizeClassStatus(body.status()));
    classes.save(row);
    if (body.sectionNames() != null) {
      for (String sectionName : body.sectionNames()) {
        if (sectionName == null || sectionName.isBlank()) continue;
        createSectionInternal(
            row.getId(),
            new SectionRequest(sectionName.trim(), null, null, null, null, null, 50, null, "ACTIVE"));
      }
    }
    return classView(row);
  }

  @Transactional
  public GradeClassView copyClass(AuthenticatedUser user, UUID sourceId, CopyClassRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeClass source = requireClass(sourceId);
    String year = clean(body.academicYear(), 16);
    String code = body.code() == null || body.code().isBlank()
        ? clean(source.getCode() + "-" + year.replace("-", ""), 32).toUpperCase()
        : clean(body.code(), 32).toUpperCase();
    if (classes.findByAcademicYearAndCode(year, code).isPresent()) {
      throw new ApiException(HttpStatus.CONFLICT, "Class code already exists for target academic year");
    }
    SchoolGradeClass copy = new SchoolGradeClass();
    copy.setAcademicYear(year);
    copy.setName(body.name() == null || body.name().isBlank() ? source.getName() : clean(body.name(), 120));
    copy.setCode(code);
    copy.setDescription(source.getDescription());
    copy.setMaxStudents(source.getMaxStudents());
    copy.setStatus("ACTIVE");
    classes.save(copy);

    Map<UUID, UUID> sectionMap = new java.util.HashMap<>();
    for (SchoolGradeSection sec : sections.findByClassIdOrderByNameAsc(source.getId())) {
      SchoolGradeSection newSec = new SchoolGradeSection();
      newSec.setClassId(copy.getId());
      newSec.setName(sec.getName());
      newSec.setRoom(sec.getRoom());
      newSec.setMaxCapacity(sec.getMaxCapacity());
      newSec.setClassTeacherId(sec.getClassTeacherId());
      newSec.setStatus(sec.getStatus());
      sections.save(newSec);
      sectionMap.put(sec.getId(), newSec.getId());
    }

    Map<UUID, UUID> subjectMap = new java.util.HashMap<>();
    for (SchoolGradeSubject sub : subjects.findByClassIdOrderBySubjectNameAsc(source.getId())) {
      SchoolGradeSubject newSub = new SchoolGradeSubject();
      newSub.setClassId(copy.getId());
      newSub.setSubjectName(sub.getSubjectName());
      newSub.setSubjectMasterId(sub.getSubjectMasterId());
      newSub.setSubjectCode(sub.getSubjectCode());
      newSub.setSubjectType(sub.getSubjectType() == null ? "REGULAR" : sub.getSubjectType());
      newSub.setWeeklyPeriods(sub.getWeeklyPeriods());
      newSub.setDurationMinutes(sub.getDurationMinutes() <= 0 ? 40 : sub.getDurationMinutes());
      newSub.setDefaultTeacherId(sub.getDefaultTeacherId());
      newSub.setDescription(sub.getDescription());
      newSub.setMaxMarks(sub.getMaxMarks());
      newSub.setPassMarks(sub.getPassMarks());
      newSub.setCompulsory(sub.isCompulsory());
      subjectIdentity.ensureIdentity(newSub, null);
      subjects.save(newSub);
      subjectMap.put(sub.getId(), newSub.getId());
    }

    if (body.copySubjectTeachers()) {
      for (var entry : sectionMap.entrySet()) {
        UUID oldSectionId = entry.getKey();
        UUID newSectionId = entry.getValue();
        for (SectionSubjectTeacher link : subjectTeachers.findBySectionId(oldSectionId)) {
          UUID newSubjectId = subjectMap.get(link.getSubjectId());
          if (newSubjectId == null) continue;
          SectionSubjectTeacher copied = new SectionSubjectTeacher();
          copied.setSectionId(newSectionId);
          copied.setSubjectId(newSubjectId);
          copied.setTeacherId(link.getTeacherId());
          subjectTeachers.save(copied);
        }
      }
    }
    return classView(copy);
  }

  public GradeClassView updateClass(AuthenticatedUser user, UUID id, GradeClassRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeClass row = requireClass(id);
    String year = clean(body.academicYear(), 16);
    String code = clean(body.code(), 32).toUpperCase();
    classes.findByAcademicYearAndCode(year, code).ifPresent(existing -> {
      if (!existing.getId().equals(id)) {
        throw new ApiException(HttpStatus.CONFLICT, "Class code already exists for this academic year");
      }
    });
    row.setAcademicYear(year);
    row.setName(clean(body.name(), 120));
    row.setCode(code);
    row.setDescription(blankToNull(body.description()));
    row.setMaxStudents(body.maxStudents());
    row.setStatus(normalizeClassStatus(body.status()));
    return classView(classes.save(row));
  }

  public GradeClassView getClass(AuthenticatedUser user, UUID id) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    requireAssignedClass(scope, id);
    return classView(requireClass(id), scope);
  }

  public List<SectionView> listSections(AuthenticatedUser user, UUID classId) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    requireAssignedClass(scope, classId);
    SchoolGradeClass grade = requireClass(classId);
    Map<UUID, String> teachers = teacherNames();
    return sections.findByClassIdOrderByNameAsc(classId).stream()
        .filter(s -> scope.allowsSection(s.getId()))
        .map(s -> sectionView(grade, s, teachers, scope, user.id()))
        .toList();
  }

  @Transactional
  public SectionView createSection(AuthenticatedUser user, UUID classId, SectionRequest body) {
    AccessGuard.requireAdmin(user);
    requireClass(classId);
    return sectionView(
        requireClass(classId),
        createSectionInternal(classId, body),
        teacherNames(),
        TeacherAssignmentScope.all(),
        user.id());
  }

  @Transactional
  public SectionView updateSection(AuthenticatedUser user, UUID sectionId, SectionRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSection section = requireSection(sectionId);
    if (body.classTeacherId() != null) {
      requireTeacher(body.classTeacherId());
    }
    applySectionFields(section, body);
    SchoolGradeClass grade = requireClass(section.getClassId());
    return sectionView(grade, sections.save(section), teacherNames(), TeacherAssignmentScope.all(), user.id());
  }

  public List<MyBatchView> myBatches(AuthenticatedUser user) {
    TeacherAssignmentScope scope = assignmentScope(user);
    Map<UUID, SchoolGradeClass> grades = classes.findAll().stream()
        .collect(Collectors.toMap(SchoolGradeClass::getId, g -> g));
    Map<UUID, String> teachers = teacherNames();
    Map<UUID, SchoolGradeSubject> subjectById = subjects.findAll().stream()
        .collect(Collectors.toMap(SchoolGradeSubject::getId, s -> s));
  List<SchoolGradeSection> visible = new ArrayList<>();
    if (user.role() == Role.STUDENT) {
      Set<UUID> sectionIds = new HashSet<>();
      for (SectionEnrollment row : enrollments.findByStudentUserIdAndStatus(user.id(), "ACTIVE")) {
        sectionIds.add(row.getSectionId());
      }
      for (UUID id : sectionIds) {
        sections.findById(id).filter(s -> "ACTIVE".equals(s.getStatus())).ifPresent(visible::add);
      }
    } else if (user.role().isAdmin() || scope.fullAccess()) {
      visible = sections.findAll().stream()
          .filter(s -> "ACTIVE".equals(s.getStatus()))
          .sorted(Comparator.comparing(SchoolGradeSection::getName, String.CASE_INSENSITIVE_ORDER))
          .toList();
    } else {
      Set<UUID> ids = scope.sectionIds();
      for (UUID id : ids) {
        sections.findById(id).filter(s -> "ACTIVE".equals(s.getStatus())).ifPresent(visible::add);
      }
      visible.sort(Comparator.comparing(SchoolGradeSection::getName, String.CASE_INSENSITIVE_ORDER));
    }
    return visible.stream()
        .map(section -> batchView(section, grades, teachers, subjectById))
        .toList();
  }

  public List<SubjectView> listSubjects(AuthenticatedUser user, UUID classId) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    requireAssignedClass(scope, classId);
    SchoolGradeClass grade = requireClass(classId);
    Map<UUID, String> names = teacherNames();
    Map<UUID, UUID> teacherBySubject = teacherBySubject();
    return subjects.findByClassIdOrderBySubjectNameAsc(classId).stream()
        .filter(s -> scope.allowsSubject(s.getId()))
        .map(s -> subjectView(grade, s, names, teacherBySubject))
        .toList();
  }

  public List<SubjectView> listAllSubjects(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    Map<UUID, SchoolGradeClass> grades = classes.findAll().stream()
        .collect(Collectors.toMap(SchoolGradeClass::getId, g -> g));
    Map<UUID, String> names = teacherNames();
    Map<UUID, UUID> teacherBySubject = teacherBySubject();
    return subjects.findAll().stream()
        .filter(s -> scope.allowsSubject(s.getId()))
        .sorted(Comparator.comparing(SchoolGradeSubject::getSubjectName, String.CASE_INSENSITIVE_ORDER))
        .map(s -> {
          SchoolGradeClass grade = grades.get(s.getClassId());
          if (grade == null) {
            grade = new SchoolGradeClass();
            grade.setName("—");
            grade.setAcademicYear("");
          }
          return subjectView(grade, s, names, teacherBySubject);
        })
        .toList();
  }

  @Transactional
  public SubjectView createSubject(AuthenticatedUser user, UUID classId, SubjectRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeClass grade = requireClass(classId);
    SchoolGradeSubject row = new SchoolGradeSubject();
    applySubject(row, classId, body);
    SchoolGradeSubject saved = subjects.save(row);
    assignDefaultTeacherToSections(saved, body.sectionIds());
    replaceSubjectChapters(saved.getId(), body.chapters());
    return subjectView(grade, saved, teacherNames(), teacherBySubject());
  }

  @Transactional
  public SubjectView updateSubject(AuthenticatedUser user, UUID subjectId, SubjectRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSubject row = subjects.findById(subjectId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    SchoolGradeClass grade = requireClass(row.getClassId());
    applySubject(row, row.getClassId(), body);
    SchoolGradeSubject saved = subjects.save(row);
    assignDefaultTeacherToSections(saved, body.sectionIds());
    if (body.chapters() != null) {
      replaceSubjectChapters(saved.getId(), body.chapters());
    }
    return subjectView(grade, saved, teacherNames(), teacherBySubject());
  }

  @Transactional
  public void deleteSubject(AuthenticatedUser user, UUID subjectId) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSubject row = subjects.findById(subjectId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    if (extraClasses.countBySubjectId(subjectId) > 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Remove extra classes for this subject first");
    }
    subjectTeachers.deleteBySubjectId(subjectId);
    subjectChapters.deleteBySubjectId(subjectId);
    subjects.delete(row);
  }

  public List<SubjectChapterView> listSubjectChapters(AuthenticatedUser user, UUID subjectId) {
    AccessGuard.requireTeacherOrAdmin(user);
    requireSubject(subjectId);
    requireAssignedSubject(assignmentScope(user), subjectId);
    return chapterViews(subjectId);
  }

  @Transactional
  public SubjectChapterView addSubjectChapter(
      AuthenticatedUser user, UUID subjectId, com.fairyland.academic.dto.ClassCatalogDtos.SubjectChapterTitleRequest body) {
    AccessGuard.requireTeacherOrAdmin(user);
    SchoolGradeSubject subject = requireSubject(subjectId);
    requireAssignedSubject(assignmentScope(user), subject.getId());
    String title = clean(body.title(), 255);
    List<SchoolGradeSubjectChapter> existing = subjectChapters.findBySubjectIdOrderBySortOrderAsc(subjectId);
    for (SchoolGradeSubjectChapter row : existing) {
      if (row.getTitle() != null && row.getTitle().equalsIgnoreCase(title)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "This chapter already exists");
      }
    }
    SchoolGradeSubjectChapter chapter = new SchoolGradeSubjectChapter();
    chapter.setSubjectId(subject.getId());
    chapter.setTitle(title);
    chapter.setSortOrder(existing.size());
    return new SubjectChapterView(
        subjectChapters.save(chapter).getId(),
        chapter.getTitle(),
        chapter.getSortOrder());
  }

  @Transactional
  public SubjectChapterView updateSubjectChapter(
      AuthenticatedUser user, UUID chapterId, com.fairyland.academic.dto.ClassCatalogDtos.SubjectChapterTitleRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSubjectChapter chapter = subjectChapters.findById(chapterId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Chapter not found"));
    chapter.setTitle(clean(body.title(), 255));
    SchoolGradeSubjectChapter saved = subjectChapters.save(chapter);
    return new SubjectChapterView(saved.getId(), saved.getTitle(), saved.getSortOrder());
  }

  @Transactional
  public void deleteSubjectChapter(AuthenticatedUser user, UUID chapterId) {
    AccessGuard.requireAdmin(user);
    if (!subjectChapters.existsById(chapterId)) {
      throw new ApiException(HttpStatus.NOT_FOUND, "Chapter not found");
    }
    subjectChapters.deleteById(chapterId);
  }

  @Transactional
  public SubjectView renameSubject(
      AuthenticatedUser user, UUID subjectId, com.fairyland.academic.dto.ClassCatalogDtos.SubjectTitlePatchRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSubject row = requireSubject(subjectId);
    SchoolGradeClass grade = requireClass(row.getClassId());
    String name = clean(body.subjectName(), 120);
    row.setSubjectName(name);
    if (row.getSubjectMasterId() != null) {
      subjectMasters.findById(row.getSubjectMasterId()).ifPresent(master -> {
        master.setName(name);
        subjectMasters.save(master);
      });
    }
    return subjectView(grade, subjects.save(row), teacherNames(), teacherBySubject());
  }

  public PagedClassEnrollments searchClassStudents(
      AuthenticatedUser user,
      UUID classId,
      UUID sectionId,
      String status,
      String search,
      int page,
      int size) {
    AccessGuard.requireTeacherOrAdmin(user);
    TeacherAssignmentScope scope = assignmentScope(user);
    requireAssignedClass(scope, classId);
    SchoolGradeClass grade = requireClass(classId);
    List<SchoolGradeSection> classSections = sections.findByClassIdOrderByNameAsc(classId).stream()
        .filter(s -> scope.allowsSection(s.getId()))
        .toList();
    if (classSections.isEmpty()) {
      return new PagedClassEnrollments(List.of(), page, size, 0, 0);
    }
    if (sectionId != null && !scope.allowsSection(sectionId)) {
      return new PagedClassEnrollments(List.of(), page, size, 0, 0);
    }
    List<UUID> sectionIds = classSections.stream().map(SchoolGradeSection::getId).toList();
    String statusFilter = status == null || status.isBlank() ? null : status.trim().toUpperCase();
    String q = search == null ? "" : search.trim();
    List<UUID> userIds = null;
    if (!q.isBlank()) {
      userIds = new ArrayList<>(studentRecords.searchUserIds(q));
      for (UserInfo student : identity.byRole(Role.STUDENT)) {
        if (student.id().toString().contains(q)
            || (student.fullName() != null && student.fullName().toLowerCase().contains(q.toLowerCase()))
            || (student.email() != null && student.email().toLowerCase().contains(q.toLowerCase()))) {
          userIds.add(student.id());
        }
      }
      if (userIds.isEmpty()) {
        return new PagedClassEnrollments(List.of(), page, size, 0, 0);
      }
    }
    int safeSize = Math.min(Math.max(size, 1), 100);
    int safePage = Math.max(page, 0);
    Pageable pageable = PageRequest.of(safePage, safeSize, Sort.by(Sort.Direction.DESC, "enrolledAt"));
    Page<SectionEnrollment> result = userIds == null
        ? enrollments.searchForClass(sectionIds, sectionId, statusFilter, pageable)
        : enrollments.searchForClassAndUsers(sectionIds, sectionId, statusFilter, userIds, pageable);
    Map<UUID, SchoolGradeSection> sectionById = classSections.stream()
        .collect(Collectors.toMap(SchoolGradeSection::getId, s -> s));
    Map<UUID, String> names = studentNames();
    List<ClassEnrollmentRow> content = result.getContent().stream()
        .map(e -> {
          SchoolGradeSection sec = sectionById.get(e.getSectionId());
          String studentCode = studentRecords.findByUserId(e.getStudentUserId())
              .map(StudentRecord::getStudentCode)
              .orElse(null);
          return new ClassEnrollmentRow(
              e.getId(),
              e.getSectionId(),
              sec == null ? "—" : sec.getName(),
              e.getStudentUserId(),
              names.getOrDefault(e.getStudentUserId(), "Student"),
              studentCode,
              e.getStatus(),
              grade.getAcademicYear(),
              grade.getName());
        })
        .toList();
    return new PagedClassEnrollments(
        content, safePage, safeSize, result.getTotalElements(), result.getTotalPages());
  }

  @Transactional
  public void assignSubjectTeacher(AuthenticatedUser user, UUID sectionId, AssignSubjectTeacherRequest body) {
    AccessGuard.requireAdmin(user);
    requireSection(sectionId);
    requireTeacher(body.teacherId());
    SchoolGradeSubject subject = subjects.findById(body.subjectId())
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    SectionSubjectTeacher link = subjectTeachers.findBySectionId(sectionId).stream()
        .filter(row -> row.getSubjectId().equals(body.subjectId()))
        .findFirst()
        .orElseGet(SectionSubjectTeacher::new);
    link.setSectionId(sectionId);
    link.setSubjectId(body.subjectId());
    link.setTeacherId(body.teacherId());
    subjectTeachers.save(link);
  }

  @Transactional(readOnly = true)
  public BatchAssignmentView batchAssignment(AuthenticatedUser user, UUID sectionId) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSection section = requireSection(sectionId);
    Map<UUID, String> names = teacherNames();
    List<UUID> teacherIds = sectionTeachers.findBySectionId(sectionId).stream()
        .map(SectionTeacher::getTeacherId)
        .toList();
    List<String> teacherNames = teacherIds.stream().map(id -> names.getOrDefault(id, "Teacher")).toList();
    UUID ct = section.getClassTeacherId();
    List<UUID> studentIds = enrollments.findBySectionIdAndStatus(sectionId, "ACTIVE").stream()
        .map(SectionEnrollment::getStudentUserId)
        .toList();
    return new BatchAssignmentView(
        sectionId,
        ct,
        ct == null ? null : names.get(ct),
        teacherIds,
        teacherNames,
        studentIds);
  }

  @Transactional
  public AssignBatchMembersResponse assignBatchMembers(
      AuthenticatedUser user, UUID sectionId, AssignBatchMembersRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSection section = requireSection(sectionId);
    int teachersAssigned = 0;
    int studentsEnrolled = 0;
    List<String> unknownPhones = new ArrayList<>();
    if (body.teacherIds() != null) {
      teachersAssigned = syncSectionTeachers(section, body.teacherIds());
    }
  Set<UUID> studentIds = new LinkedHashSet<>();
    if (body.studentUserIds() != null) {
      studentIds.addAll(body.studentUserIds());
    }
    if (body.studentPhones() != null) {
      for (String raw : body.studentPhones()) {
        UUID resolved = resolveStudentByPhone(raw).orElse(null);
        if (resolved == null) {
          unknownPhones.add(raw);
        } else {
          studentIds.add(resolved);
        }
      }
    }
    for (UUID studentUserId : studentIds) {
      enrollStudentAfterOnlinePurchase(sectionId, studentUserId);
      studentsEnrolled++;
    }
    return new AssignBatchMembersResponse(teachersAssigned, studentsEnrolled, unknownPhones);
  }

  /** Called after Razorpay capture or admin bulk assign (idempotent). */
  @Transactional
  public void enrollStudentAfterOnlinePurchase(UUID sectionId, UUID studentUserId) {
    SchoolGradeSection section = requireSection(sectionId);
    SchoolGradeClass grade = requireClass(section.getClassId());
    requireStudent(studentUserId);
    var already = enrollments.findBySectionIdAndStudentUserId(sectionId, studentUserId);
    if (already.isPresent() && "ACTIVE".equals(already.get().getStatus())) {
      return;
    }
    ensureNotEnrolledSameYear(studentUserId, grade.getAcademicYear(), sectionId);
    int active = (int) enrollments.countBySectionIdAndStatus(sectionId, "ACTIVE");
    if (active >= section.getMaxCapacity()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Batch is at capacity");
    }
    SectionEnrollment row = enrollments.findBySectionIdAndStudentUserId(sectionId, studentUserId)
        .orElseGet(SectionEnrollment::new);
    row.setSectionId(sectionId);
    row.setStudentUserId(studentUserId);
    row.setStatus("ACTIVE");
    enrollments.save(row);
    String batchLabel = section.getDisplayName() != null && !section.getDisplayName().isBlank()
        ? section.getDisplayName()
        : section.getName();
    syncAdmissionEnrollment(studentUserId, grade.getName(), batchLabel, "ACTIVE");
  }

  private int syncSectionTeachers(SchoolGradeSection section, List<UUID> teacherIds) {
    List<UUID> unique = teacherIds.stream().filter(Objects::nonNull).distinct().toList();
    for (UUID id : unique) {
      requireTeacher(id);
    }
    sectionTeachers.deleteBySectionId(section.getId());
    for (UUID id : unique) {
      SectionTeacher row = new SectionTeacher();
      row.setSectionId(section.getId());
      row.setTeacherId(id);
      sectionTeachers.save(row);
    }
    if (!unique.isEmpty() && section.getClassTeacherId() == null) {
      section.setClassTeacherId(unique.get(0));
      sections.save(section);
    }
    return unique.size();
  }

  private Optional<UUID> resolveStudentByPhone(String raw) {
    if (raw == null || raw.isBlank()) {
      return Optional.empty();
    }
    String needle = normalizePhone(raw);
    if (needle.isEmpty()) {
      return Optional.empty();
    }
    for (var student : studentRecords.findAll()) {
      if (student.getUserId() == null || student.getPhone() == null) {
        continue;
      }
      if (normalizePhone(student.getPhone()).equals(needle)) {
        return Optional.of(student.getUserId());
      }
    }
    for (UserInfo user : identity.byRole(Role.STUDENT)) {
      if (user.phone() == null) {
        continue;
      }
      if (normalizePhone(user.phone()).equals(needle)) {
        return Optional.of(user.id());
      }
    }
    return Optional.empty();
  }

  private static String normalizePhone(String value) {
    String digits = value.replaceAll("\\D", "");
    if (digits.length() > 10) {
      return digits.substring(digits.length() - 10);
    }
    return digits;
  }

  @Transactional
  public EnrollmentView enrollStudent(AuthenticatedUser user, UUID sectionId, EnrollStudentRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeSection section = requireSection(sectionId);
    SchoolGradeClass grade = requireClass(section.getClassId());
    enrollStudentAfterOnlinePurchase(sectionId, body.studentUserId());
    SectionEnrollment row = enrollments.findBySectionIdAndStudentUserId(sectionId, body.studentUserId())
        .orElseThrow();
    return enrollmentViewFixed(grade, section, row);
  }

  @Transactional
  public EnrollmentView transferStudent(AuthenticatedUser user, UUID enrollmentId, TransferStudentRequest body) {
    AccessGuard.requireAdmin(user);
    SectionEnrollment row = enrollments.findById(enrollmentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Enrollment not found"));
    SchoolGradeSection from = requireSection(row.getSectionId());
    SchoolGradeSection to = requireSection(body.toSectionId());
    if (!from.getClassId().equals(to.getClassId())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Transfer within the same class only (use promote for next class)");
    }
    int active = (int) enrollments.countBySectionIdAndStatus(to.getId(), "ACTIVE");
    if (active >= to.getMaxCapacity()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Target section is at capacity");
    }
    row.setStatus("TRANSFERRED");
    enrollments.save(row);
    SectionEnrollment moved = new SectionEnrollment();
    moved.setSectionId(to.getId());
    moved.setStudentUserId(row.getStudentUserId());
    moved.setStatus("ACTIVE");
    enrollments.save(moved);
    SchoolGradeClass grade = requireClass(to.getClassId());
    return enrollmentViewFixed(grade, to, moved);
  }

  @Transactional
  public EnrollmentView promoteStudent(AuthenticatedUser user, UUID enrollmentId, PromoteStudentRequest body) {
    AccessGuard.requireAdmin(user);
    SectionEnrollment row = enrollments.findById(enrollmentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Enrollment not found"));
    if (!"ACTIVE".equals(row.getStatus())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only an active enrollment can be promoted");
    }
    return moveToClass(row, requireClass(body.toClassId()), body.toSectionId(), "PROMOTED");
  }

  @Transactional
  public List<EnrollmentView> promoteClass(AuthenticatedUser user, UUID classId, PromoteStudentRequest body) {
    AccessGuard.requireAdmin(user);
    SchoolGradeClass from = requireClass(classId);
    SchoolGradeClass toClass = requireClass(body.toClassId());
    if (from.getId().equals(toClass.getId())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a different class for promotion");
    }
    List<EnrollmentView> moved = new ArrayList<>();
    for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(from.getId())) {
      UUID targetSection = body.toSectionId();
      if (targetSection == null) {
        targetSection = sections.findByClassIdOrderByNameAsc(toClass.getId()).stream()
            .filter(item -> item.getName().equalsIgnoreCase(section.getName()))
            .map(SchoolGradeSection::getId)
            .findFirst()
            .orElse(null);
      }
      for (SectionEnrollment row : enrollments.findBySectionIdAndStatus(section.getId(), "ACTIVE")) {
        moved.add(moveToClass(row, toClass, targetSection, "PROMOTED"));
      }
    }
    return moved;
  }

  @Transactional
  public EnrollmentView withdrawStudent(AuthenticatedUser user, UUID enrollmentId) {
    AccessGuard.requireAdmin(user);
    SectionEnrollment row = enrollments.findById(enrollmentId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Enrollment not found"));
    row.setStatus("WITHDRAWN");
    enrollments.save(row);
    syncAdmissionEnrollment(row.getStudentUserId(), null, null, "WITHDRAWN");
    SchoolGradeSection section = requireSection(row.getSectionId());
    return enrollmentViewFixed(requireClass(section.getClassId()), section, row);
  }

  private EnrollmentView moveToClass(SectionEnrollment row, SchoolGradeClass toClass, UUID toSectionId, String oldStatus) {
    SchoolGradeSection from = requireSection(row.getSectionId());
    if (from.getClassId().equals(toClass.getId())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Student is already in that class. Use section transfer instead.");
    }
    SchoolGradeSection to = resolveTargetSection(toClass, toSectionId, from.getName());
    int active = (int) enrollments.countBySectionIdAndStatus(to.getId(), "ACTIVE");
    if (active >= to.getMaxCapacity()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Target section is at capacity");
    }
    row.setStatus(oldStatus);
    enrollments.save(row);
    SectionEnrollment moved = new SectionEnrollment();
    moved.setSectionId(to.getId());
    moved.setStudentUserId(row.getStudentUserId());
    moved.setStatus("ACTIVE");
    enrollments.save(moved);
    syncAdmissionEnrollment(row.getStudentUserId(), toClass.getName(), to.getName(), "ACTIVE");
    return enrollmentViewFixed(toClass, to, moved);
  }

  private SchoolGradeSection resolveTargetSection(SchoolGradeClass toClass, UUID toSectionId, String fromSectionName) {
    List<SchoolGradeSection> targets = sections.findByClassIdOrderByNameAsc(toClass.getId());
    if (targets.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Create a section in the next class first");
    }
    if (toSectionId != null) {
      SchoolGradeSection chosen = requireSection(toSectionId);
      if (!chosen.getClassId().equals(toClass.getId())) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "That section is not in the target class");
      }
      return chosen;
    }
    return targets.stream()
        .filter(item -> item.getName().equalsIgnoreCase(fromSectionName))
        .findFirst()
        .orElse(targets.get(0));
  }

  private void syncAdmissionEnrollment(UUID studentUserId, String className, String sectionName, String status) {
    studentRecords.findByUserId(studentUserId).ifPresent(student ->
        studentEnrollments.findByStudentId(student.getId()).ifPresent(enrollment -> {
          if (className != null) enrollment.setClassName(className);
          if (sectionName != null) enrollment.setBatchName(sectionName);
          if (status != null) enrollment.setEnrollmentStatus(status);
          studentEnrollments.save(enrollment);
        }));
  }

  public List<EnrollmentView> listEnrollments(AuthenticatedUser user, UUID sectionId) {
    AccessGuard.requireTeacherOrAdmin(user);
    requireAssignedSection(assignmentScope(user), sectionId);
    SchoolGradeSection section = requireSection(sectionId);
    SchoolGradeClass grade = requireClass(section.getClassId());
    return enrollments.findBySectionIdAndStatus(sectionId, "ACTIVE").stream()
        .map(e -> enrollmentViewFixed(grade, section, e))
        .toList();
  }

  public List<TeacherOption> teachers(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    if (!user.role().isAdmin()) {
      return identity.byRole(Role.TEACHER).stream()
          .filter(t -> t.id().equals(user.id()))
          .map(t -> new TeacherOption(t.id(), t.fullName(), t.email()))
          .toList();
    }
    return identity.byRole(Role.TEACHER).stream()
        .map(t -> new TeacherOption(t.id(), t.fullName(), t.email()))
        .toList();
  }

  private SchoolGradeSection createSectionInternal(UUID classId, SectionRequest body) {
    sections.findByClassIdOrderByNameAsc(classId).stream()
        .filter(s -> s.getName().equalsIgnoreCase(body.name()))
        .findFirst()
        .ifPresent(s -> {
          throw new ApiException(HttpStatus.CONFLICT, "Section name already exists for this class");
        });
    if (body.classTeacherId() != null) {
      requireTeacher(body.classTeacherId());
    }
    SchoolGradeSection section = new SchoolGradeSection();
    section.setClassId(classId);
    applySectionFields(section, body);
    return sections.save(section);
  }

  private void applySectionFields(SchoolGradeSection section, SectionRequest body) {
    section.setName(clean(body.name(), 64));
    section.setDisplayName(blankToNull(body.displayName()));
    section.setScheduleSummary(blankToNull(body.scheduleSummary()));
    section.setScheduleDays(blankToNull(body.scheduleDays()));
    section.setDescription(blankToNull(body.description()));
    section.setRoom(blankToNull(body.room()));
    section.setMaxCapacity(body.maxCapacity());
    section.setClassTeacherId(body.classTeacherId());
    section.setStatus(normalizeSectionStatus(body.status()));
  }

  private MyBatchView batchView(
      SchoolGradeSection section,
      Map<UUID, SchoolGradeClass> grades,
      Map<UUID, String> teachers,
      Map<UUID, SchoolGradeSubject> subjectById) {
    SchoolGradeClass grade = grades.getOrDefault(section.getClassId(), new SchoolGradeClass());
    int students = (int) enrollments.countBySectionIdAndStatus(section.getId(), "ACTIVE");
    List<BatchSubjectLine> subjectLines = new ArrayList<>();
    for (SectionSubjectTeacher link : subjectTeachers.findBySectionId(section.getId())) {
      SchoolGradeSubject subject = subjectById.get(link.getSubjectId());
      String subjectName = subject == null ? "Subject" : subject.getSubjectName();
      subjectLines.add(new BatchSubjectLine(
          link.getSubjectId(),
          subjectName,
          link.getTeacherId(),
          teachers.getOrDefault(link.getTeacherId(), "Teacher"),
          null,
          null));
    }
    subjectLines.sort(Comparator.comparing(BatchSubjectLine::subjectName, String.CASE_INSENSITIVE_ORDER));
    String title = section.getDisplayName() != null && !section.getDisplayName().isBlank()
        ? section.getDisplayName()
        : section.getName();
    return new MyBatchView(
        section.getId(),
        section.getClassId(),
        grade.getName() == null ? "—" : grade.getName(),
        grade.getAcademicYear() == null ? "" : grade.getAcademicYear(),
        section.getName(),
        title,
        section.getScheduleSummary(),
        section.getScheduleDays(),
        section.getDescription(),
        students,
        subjectLines.size(),
        section.getStatus(),
        subjectLines);
  }

  private void ensureNotEnrolledSameYear(UUID studentUserId, String academicYear, UUID exceptSectionId) {
    for (SchoolGradeClass grade : classes.findByAcademicYearOrderByNameAsc(academicYear)) {
      for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(grade.getId())) {
        if (section.getId().equals(exceptSectionId)) continue;
        enrollments.findBySectionIdAndStudentUserId(section.getId(), studentUserId).ifPresent(row -> {
          if ("ACTIVE".equals(row.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "Student is already enrolled in this academic year");
          }
        });
      }
    }
  }

  private GradeClassView classView(SchoolGradeClass row) {
    return classView(row, TeacherAssignmentScope.all());
  }

  private GradeClassView classView(SchoolGradeClass row, TeacherAssignmentScope scope) {
    var gradeSections = sections.findByClassIdOrderByNameAsc(row.getId()).stream()
        .filter(s -> scope.allowsSection(s.getId()))
        .toList();
    int students = 0;
    int classTeachers = 0;
    Set<UUID> teachers = new HashSet<>();
    List<String> labels = new ArrayList<>();
    for (SchoolGradeSection section : gradeSections) {
      if ("ACTIVE".equals(section.getStatus())) {
        labels.add(section.getName());
      }
      students += (int) enrollments.countBySectionIdAndStatus(section.getId(), "ACTIVE");
      if (section.getClassTeacherId() != null) {
        classTeachers++;
        teachers.add(section.getClassTeacherId());
      }
      subjectTeachers.findBySectionId(section.getId()).forEach(link -> teachers.add(link.getTeacherId()));
    }
    String sectionLabels = labels.isEmpty() ? "—" : String.join(", ", labels);
    return new GradeClassView(
        row.getId(),
        row.getAcademicYear(),
        row.getName(),
        row.getCode(),
        row.getDescription(),
        row.getMaxStudents(),
        row.getStatus(),
        gradeSections.size(),
        sectionLabels,
        students,
        classTeachers,
        teachers.size(),
        row.getCreatedAt(),
        row.getUpdatedAt());
  }

  private SectionView sectionView(
      SchoolGradeClass grade,
      SchoolGradeSection section,
      Map<UUID, String> teachers,
      TeacherAssignmentScope scope,
      UUID viewerId) {
    int studentCount = (int) enrollments.countBySectionIdAndStatus(section.getId(), "ACTIVE");
    List<ClassPeriod> relevantPeriods = scope.fullAccess()
        ? periods.findAll()
        : periods.findByTeacherIdOrderByStartTimeAsc(viewerId);
    List<SubjectTeacherLine> lines = new ArrayList<>();
    Set<String> seenSubjects = new HashSet<>();
    for (SectionSubjectTeacher link : subjectTeachers.findBySectionId(section.getId())) {
      if (!scope.fullAccess() && !viewerId.equals(link.getTeacherId())) {
        continue;
      }
      if (!scope.fullAccess() && !scope.allowsSubject(link.getSubjectId())) {
        continue;
      }
      subjects.findById(link.getSubjectId()).ifPresent(sub -> {
        ClassPeriod match = matchingPeriod(relevantPeriods, grade, section, sub.getSubjectName(), link.getTeacherId());
        lines.add(new SubjectTeacherLine(
            sub.getSubjectName(),
            link.getTeacherId(),
            teachers.getOrDefault(link.getTeacherId(), "Teacher"),
            match == null ? null : match.getStartTime(),
            match == null ? null : match.getEndTime()));
        if (sub.getSubjectName() != null) {
          seenSubjects.add(sub.getSubjectName().toLowerCase());
        }
      });
    }
    if (!scope.fullAccess()) {
      for (ClassPeriod period : relevantPeriods) {
        if (!periodMatchesSection(period, grade, section)) {
          continue;
        }
        String subjectName = period.getSubjectName();
        if (subjectName != null && seenSubjects.contains(subjectName.toLowerCase())) {
          continue;
        }
        lines.add(new SubjectTeacherLine(
            subjectName,
            period.getTeacherId(),
            teachers.getOrDefault(period.getTeacherId(), "Teacher"),
            period.getStartTime(),
            period.getEndTime()));
        if (subjectName != null) {
          seenSubjects.add(subjectName.toLowerCase());
        }
      }
    }
    UUID ct = section.getClassTeacherId();
    UUID visibleClassTeacherId = ct;
    String classTeacherName = null;
    if (ct != null) {
      if (scope.fullAccess() || ct.equals(viewerId)) {
        classTeacherName = teachers.get(ct);
      } else {
        visibleClassTeacherId = null;
      }
    }
    String batchTitle = section.getDisplayName() != null && !section.getDisplayName().isBlank()
        ? section.getDisplayName()
        : section.getName();
    List<UUID> batchTeacherIds = new ArrayList<>();
    List<String> batchTeacherNames = new ArrayList<>();
    for (SectionTeacher link : sectionTeachers.findBySectionId(section.getId())) {
      if (!scope.fullAccess() && !link.getTeacherId().equals(viewerId)) {
        continue;
      }
      batchTeacherIds.add(link.getTeacherId());
      batchTeacherNames.add(teachers.getOrDefault(link.getTeacherId(), "Teacher"));
    }
    return new SectionView(
        section.getId(),
        section.getClassId(),
        grade.getName(),
        grade.getAcademicYear(),
        section.getName(),
        batchTitle,
        section.getScheduleSummary(),
        section.getScheduleDays(),
        section.getDescription(),
        section.getRoom(),
        section.getMaxCapacity(),
        studentCount,
        visibleClassTeacherId,
        classTeacherName,
        section.getStatus(),
        lines,
        batchTeacherIds,
        batchTeacherNames);
  }

  private void addPeriodAssignments(
      List<ClassPeriod> myPeriods, Set<UUID> classIds, Set<UUID> sectionIds, Set<UUID> subjectIds) {
    if (myPeriods.isEmpty()) {
      return;
    }
    List<SchoolGradeClass> allClasses = classes.findAll();
    for (ClassPeriod period : myPeriods) {
      for (SchoolGradeClass grade : allClasses) {
        if (!periodMatchesClass(period, grade)) {
          continue;
        }
        classIds.add(grade.getId());
        List<SchoolGradeSection> gradeSections = sections.findByClassIdOrderByNameAsc(grade.getId());
        boolean matchedSection = false;
        for (SchoolGradeSection section : gradeSections) {
          if (periodMatchesSection(period, grade, section)) {
            sectionIds.add(section.getId());
            matchedSection = true;
          }
        }
        String periodSection = period.getSectionName() == null ? "" : period.getSectionName().trim();
        String periodClass = period.getClassName() == null ? "" : period.getClassName().trim();
        boolean namedInClass = gradeSections.stream().anyMatch(section -> {
          String sectionName = section.getName() == null ? "" : section.getName().trim().toLowerCase();
          return periodClass.toLowerCase().endsWith("-" + sectionName)
              || periodClass.toLowerCase().endsWith(" " + sectionName);
        });
        if (!matchedSection && periodSection.isEmpty() && !namedInClass) {
          for (SchoolGradeSection section : gradeSections) {
            sectionIds.add(section.getId());
          }
        }
        if (period.getSubjectName() != null) {
          for (SchoolGradeSubject subject : subjects.findByClassIdOrderBySubjectNameAsc(grade.getId())) {
            if (period.getSubjectName().equalsIgnoreCase(subject.getSubjectName())) {
              subjectIds.add(subject.getId());
            }
          }
        }
      }
    }
  }

  private ClassPeriod matchingPeriod(
      List<ClassPeriod> rows,
      SchoolGradeClass grade,
      SchoolGradeSection section,
      String subjectName,
      UUID teacherId) {
    return rows.stream()
        .filter(period -> teacherId == null || teacherId.equals(period.getTeacherId()))
        .filter(period -> periodMatchesSection(period, grade, section))
        .filter(period -> subjectName == null
            || subjectName.equalsIgnoreCase(period.getSubjectName()))
        .findFirst()
        .orElse(null);
  }

  private boolean periodMatchesClass(ClassPeriod period, SchoolGradeClass grade) {
    String periodClass = period.getClassName() == null ? "" : period.getClassName().trim();
    String gradeName = grade.getName() == null ? "" : grade.getName().trim();
    if (periodClass.isEmpty() || gradeName.isEmpty()) {
      return false;
    }
    String p = periodClass.toLowerCase();
    String g = gradeName.toLowerCase();
    return p.equals(g) || p.startsWith(g + "-") || p.startsWith(g + " ");
  }

  private boolean periodMatchesSection(ClassPeriod period, SchoolGradeClass grade, SchoolGradeSection section) {
    if (!periodMatchesClass(period, grade)) {
      return false;
    }
    String sectionName = section.getName() == null ? "" : section.getName().trim();
    if (sectionName.isEmpty()) {
      return true;
    }
    String periodSection = period.getSectionName() == null ? "" : period.getSectionName().trim();
    String periodClass = period.getClassName() == null ? "" : period.getClassName().trim().toLowerCase();
    String gradeName = grade.getName() == null ? "" : grade.getName().trim().toLowerCase();
    String needle = sectionName.toLowerCase();
    if (!periodSection.isEmpty()) {
      return periodSection.equalsIgnoreCase(sectionName)
          || periodClass.endsWith("-" + needle)
          || periodClass.endsWith(" " + needle);
    }
    if (periodClass.equals(gradeName)) {
      return true;
    }
    return periodClass.endsWith("-" + needle) || periodClass.endsWith(" " + needle);
  }

  public GradeSubjectInfo gradeSubjectInfo(UUID subjectId) {
    SchoolGradeSubject row = subjects.findById(subjectId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
    SchoolGradeClass grade = requireClass(row.getClassId());
    return new GradeSubjectInfo(
        row.getId(),
        row.getPublicId(),
        row.getSubjectCode(),
        row.getSubjectName(),
        grade.getId(),
        grade.getName());
  }

  @Transactional
  public void assignStudentSubjects(
      AuthenticatedUser user, UUID studentUserId, AssignStudentSubjectsRequest body) {
    AccessGuard.requireAdmin(user);
    if (body.subjectIds() == null || body.subjectIds().isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose at least one subject");
    }
    for (UUID subjectId : body.subjectIds()) {
      subjects.findById(subjectId)
          .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Subject not found: " + subjectId));
      if (studentSubjectLinks.existsByStudentUserIdAndSubjectId(studentUserId, subjectId)) {
        continue;
      }
      StudentSubjectLink link = new StudentSubjectLink();
      link.setStudentUserId(studentUserId);
      link.setSubjectId(subjectId);
      link.setSectionId(body.sectionId());
      studentSubjectLinks.save(link);
    }
  }

  private void applySubject(SchoolGradeSubject row, UUID classId, SubjectRequest body) {
    boolean isNew = row.getId() == null;
    String name = clean(body.subjectName(), 120);
    String preferredCode = body.subjectCode();
    String type = normalizeSubjectType(body.subjectType());
    int duration = body.durationMinutes() == null ? 40 : body.durationMinutes();
    if (isNew) {
      subjectIdentity.ensureIdentity(row, preferredCode);
    } else {
      if (row.getPublicId() == null || row.getPublicId().isBlank()) {
        subjectIdentity.ensureIdentity(row, preferredCode);
      } else if (preferredCode != null && !preferredCode.isBlank()) {
        row.setSubjectCode(preferredCode.trim().toUpperCase());
      }
    }
    String code = row.getSubjectCode();
    SchoolSubjectMaster master = upsertSubjectMaster(name, code, body.description());
    row.setClassId(classId);
    row.setSubjectMasterId(master.getId());
    row.setSubjectName(name);
    row.setSubjectType(type);
    row.setWeeklyPeriods(body.weeklyPeriods());
    row.setDurationMinutes(duration);
    row.setDefaultTeacherId(body.defaultTeacherId());
    row.setDescription(blankToNull(body.description()));
    row.setMaxMarks(body.maxMarks());
    row.setPassMarks(body.passMarks());
    row.setCompulsory(body.compulsory());
    if (body.defaultTeacherId() != null) {
      requireTeacher(body.defaultTeacherId());
    }
  }

  private SchoolSubjectMaster upsertSubjectMaster(String name, String code, String description) {
    SchoolSubjectMaster master = subjectMasters.findByCodeIgnoreCase(code)
        .or(() -> subjectMasters.findByNameIgnoreCase(name))
        .orElseGet(SchoolSubjectMaster::new);
    master.setName(name);
    master.setCode(code);
    if (description != null && !description.isBlank()) {
      master.setDescription(description.trim());
    }
    return subjectMasters.save(master);
  }

  private void assignDefaultTeacherToSections(SchoolGradeSubject subject, List<UUID> onlySectionIds) {
    UUID teacherId = subject.getDefaultTeacherId();
    if (teacherId == null) {
      return;
    }
    Set<UUID> filter = onlySectionIds == null || onlySectionIds.isEmpty()
        ? null
        : new HashSet<>(onlySectionIds);
    for (SchoolGradeSection section : sections.findByClassIdOrderByNameAsc(subject.getClassId())) {
      if (filter != null && !filter.contains(section.getId())) {
        continue;
      }
      SectionSubjectTeacher link = subjectTeachers.findBySectionId(section.getId()).stream()
          .filter(row -> row.getSubjectId().equals(subject.getId()))
          .findFirst()
          .orElseGet(SectionSubjectTeacher::new);
      link.setSectionId(section.getId());
      link.setSubjectId(subject.getId());
      link.setTeacherId(teacherId);
      subjectTeachers.save(link);
    }
  }

  private Map<UUID, UUID> teacherBySubject() {
    Map<UUID, UUID> map = new java.util.HashMap<>();
    for (SectionSubjectTeacher link : subjectTeachers.findAll()) {
      map.putIfAbsent(link.getSubjectId(), link.getTeacherId());
    }
    return map;
  }

  private SubjectView subjectView(
      SchoolGradeClass grade, SchoolGradeSubject row, Map<UUID, String> names, Map<UUID, UUID> teacherBySubject) {
    UUID teacherId = row.getDefaultTeacherId() != null
        ? row.getDefaultTeacherId()
        : teacherBySubject.get(row.getId());
    String type = row.getSubjectType() == null || row.getSubjectType().isBlank() ? "REGULAR" : row.getSubjectType();
    int duration = row.getDurationMinutes() <= 0 ? 40 : row.getDurationMinutes();
    String code = row.getSubjectCode() == null || row.getSubjectCode().isBlank()
        ? subjectCode(row.getSubjectName(), null)
        : row.getSubjectCode();
    return new SubjectView(
        row.getId(),
        row.getClassId(),
        grade.getName(),
        grade.getAcademicYear(),
        row.getSubjectName(),
        code,
        type,
        row.getWeeklyPeriods(),
        duration,
        row.getWeeklyPeriods() * duration,
        teacherId,
        teacherId == null ? null : names.get(teacherId),
        row.getDescription(),
        row.getMaxMarks(),
        row.getPassMarks(),
        row.isCompulsory(),
        row.getId(),
        row.getPublicId(),
        chapterViews(row.getId()));
  }

  private List<SubjectChapterView> chapterViews(UUID subjectId) {
    return subjectChapters.findBySubjectIdOrderBySortOrderAsc(subjectId).stream()
        .map(row -> new SubjectChapterView(row.getId(), row.getTitle(), row.getSortOrder()))
        .toList();
  }

  private void replaceSubjectChapters(UUID subjectId, List<String> rawTitles) {
    if (rawTitles == null) {
      return;
    }
    subjectChapters.deleteBySubjectId(subjectId);
    int order = 0;
    for (String raw : rawTitles) {
      if (raw == null || raw.isBlank()) {
        continue;
      }
      SchoolGradeSubjectChapter chapter = new SchoolGradeSubjectChapter();
      chapter.setSubjectId(subjectId);
      chapter.setTitle(clean(raw.trim(), 255));
      chapter.setSortOrder(order++);
      subjectChapters.save(chapter);
    }
  }

  private SchoolGradeSubject requireSubject(UUID subjectId) {
    return subjects.findById(subjectId)
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Subject not found"));
  }

  private static String subjectCode(String name, String provided) {
    if (provided != null && !provided.isBlank()) {
      return provided.trim().toUpperCase();
    }
    String compact = name.replaceAll("[^A-Za-z]", "").toUpperCase();
    if (compact.length() <= 4) {
      return compact.isEmpty() ? "SUBJ" : compact;
    }
    return compact.substring(0, 4);
  }

  private static String normalizeSubjectType(String type) {
    String value = type == null || type.isBlank() ? "REGULAR" : type.trim().toUpperCase();
    if (!Set.of("REGULAR", "EXTRA").contains(value)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Subject type must be Regular or Extra");
    }
    return value;
  }

  private EnrollmentView enrollmentViewFixed(SchoolGradeClass grade, SchoolGradeSection section, SectionEnrollment row) {
    Map<UUID, String> names = studentNames();
    return new EnrollmentView(
        row.getId(),
        row.getSectionId(),
        row.getStudentUserId(),
        names.getOrDefault(row.getStudentUserId(), "Student"),
        row.getStatus(),
        grade.getName() + " - " + section.getName(),
        grade.getName());
  }

  private SchoolGradeClass requireClass(UUID id) {
    return classes.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Class not found"));
  }

  private SchoolGradeSection requireSection(UUID id) {
    return sections.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Section not found"));
  }

  private void requireTeacher(UUID id) {
    boolean ok = identity.byRole(Role.TEACHER).stream().anyMatch(t -> t.id().equals(id));
    if (!ok) throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a valid teacher");
  }

  private void requireStudent(UUID id) {
    boolean ok = identity.byRole(Role.STUDENT).stream().anyMatch(t -> t.id().equals(id));
    if (!ok) throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a valid student");
  }

  private Map<UUID, String> teacherNames() {
    return identity.byRole(Role.TEACHER).stream()
        .collect(Collectors.toMap(UserInfo::id, u -> label(u), (a, b) -> a));
  }

  private Map<UUID, String> studentNames() {
    return identity.byRole(Role.STUDENT).stream()
        .collect(Collectors.toMap(UserInfo::id, u -> label(u), (a, b) -> a));
  }

  private static String label(UserInfo user) {
    if (user.fullName() != null && !user.fullName().isBlank()) return user.fullName();
    return user.email();
  }

  private static String clean(String value, int max) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty() || cleaned.length() > max) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid text length");
    }
    return cleaned;
  }

  private static String blankToNull(String value) {
    if (value == null || value.isBlank()) return null;
    return value.trim();
  }

  private static String normalizeClassStatus(String status) {
    String s = status == null ? "ACTIVE" : status.trim().toUpperCase();
    if (!Set.of("ACTIVE", "INACTIVE", "ARCHIVED").contains(s)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Status must be ACTIVE, INACTIVE or ARCHIVED");
    }
    return s;
  }

  private static String normalizeSectionStatus(String status) {
    String s = status == null ? "ACTIVE" : status.trim().toUpperCase();
    if (!Set.of("ACTIVE", "INACTIVE").contains(s)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Status must be ACTIVE or INACTIVE");
    }
    return s;
  }
}
