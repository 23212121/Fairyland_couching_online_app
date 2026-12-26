package com.fairyland.assessment.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.assessment.domain.AnswerEvaluation;
import com.fairyland.assessment.domain.AnswerType;
import com.fairyland.assessment.domain.AttemptStatus;
import com.fairyland.assessment.domain.CoachingTest;
import com.fairyland.assessment.domain.EvaluationMode;
import com.fairyland.assessment.domain.QuestionOption;
import com.fairyland.assessment.domain.StudentAnswer;
import com.fairyland.assessment.domain.StudentTest;
import com.fairyland.assessment.domain.TestQuestion;
import com.fairyland.assessment.domain.TestStatus;
import com.fairyland.assessment.dto.TestDtos.AnalyticsView;
import com.fairyland.assessment.dto.TestDtos.AnswerInput;
import com.fairyland.assessment.dto.TestDtos.AttemptResult;
import com.fairyland.assessment.dto.TestDtos.GiveTestRequest;
import com.fairyland.assessment.dto.TestDtos.GradeRequest;
import com.fairyland.assessment.dto.TestDtos.OptionInput;
import com.fairyland.assessment.dto.TestDtos.OptionView;
import com.fairyland.assessment.dto.TestDtos.QuestionInput;
import com.fairyland.assessment.dto.TestDtos.QuestionView;
import com.fairyland.assessment.dto.TestDtos.SaveAnswersRequest;
import com.fairyland.assessment.dto.TestDtos.SaveTestRequest;
import com.fairyland.assessment.dto.TestDtos.SavedAnswerView;
import com.fairyland.assessment.dto.TestDtos.TakeView;
import com.fairyland.assessment.dto.TestDtos.TestDetail;
import com.fairyland.assessment.dto.TestDtos.TestSummary;
import com.fairyland.assessment.repo.CoachingTestRepository;
import com.fairyland.assessment.repo.StudentAnswerRepository;
import com.fairyland.assessment.repo.StudentTestRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Random;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TestService {
  private final CoachingTestRepository tests;
  private final StudentTestRepository attempts;
  private final StudentAnswerRepository answers;
  private final AcademicClient academic;
  private final IdentityClient identity;

  @Autowired
  public TestService(CoachingTestRepository tests, StudentTestRepository attempts, StudentAnswerRepository answers, AcademicClient academic, IdentityClient identity) {
    this.tests = tests;
    this.attempts = attempts;
    this.answers = answers;
    this.academic = academic;
    this.identity = identity;
  }

  public List<TestSummary> list(AuthenticatedUser user, String status) {
    AccessGuard.requireCoachingAccess(user);
    List<CoachingTest> rows;
    if (user.role().isAdmin() || user.role() == Role.TEACHER) {
      rows = tests.findAllByOrderByCreatedAtDesc();
    } else {
      rows = tests.findByStatusInOrderByStartAtAsc(List.of(TestStatus.PUBLISHED, TestStatus.CLOSED)).stream()
          .filter(test -> {
            try {
              return academic.access(test.getCourseId(), user.id(), user.role()).state().enrolled();
            } catch (RuntimeException ex) {
              return false;
            }
          })
          .toList();
    }
    if (status != null && !status.isBlank()) {
      TestStatus wanted = parseStatus(status);
      rows = rows.stream().filter(test -> test.getStatus() == wanted).toList();
    }
    Map<UUID, String> courseTitles = new LinkedHashMap<>();
    Map<UUID, String> subjectTitles = new LinkedHashMap<>();
    return rows.stream().map(test -> summary(user, test, courseTitles, subjectTitles)).toList();
  }

  public TestDetail get(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    boolean staff = staff(user, test);
    if (!staff && test.getStatus() == TestStatus.DRAFT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This test is not published");
    }
    return detail(user, test, staff);
  }

  @Transactional
  public TestDetail create(AuthenticatedUser user, SaveTestRequest request) {
    SubjectInfo subject = academic.subject(request.subjectId());
    requireStaff(user, subject.courseId());
    CoachingTest test = new CoachingTest();
    test.setCourseId(subject.courseId());
    test.setSubjectId(subject.id());
    test.setTeacherId(user.id());
    test.setCreatedBy(user.id());
    apply(test, request, subject);
    tests.save(test);
    return detail(user, test, true);
  }

  @Transactional
  public TestDetail update(AuthenticatedUser user, UUID id, SaveTestRequest request) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    if (test.getStatus() != TestStatus.DRAFT) {
      throw new ApiException(HttpStatus.CONFLICT, "Unpublish the test before editing it");
    }
    if (attempts.countByTestId(id) > 0) {
      throw new ApiException(HttpStatus.CONFLICT, "Students have already opened this test");
    }
    SubjectInfo subject = academic.subject(request.subjectId());
    requireStaff(user, subject.courseId());
    test.setCourseId(subject.courseId());
    test.setSubjectId(subject.id());
    test.getQuestions().clear();
    apply(test, request, subject);
    return detail(user, tests.save(test), true);
  }

  @Transactional
  public TestDetail duplicate(AuthenticatedUser user, UUID id) {
    CoachingTest source = load(id);
    requireStaff(user, source.getCourseId());
    CoachingTest copy = new CoachingTest();
    copy.setName(trimName("Copy of " + source.getName()));
    copy.setDescription(source.getDescription());
    copy.setCourseId(source.getCourseId());
    copy.setSubjectId(source.getSubjectId());
    copy.setMenuId(source.getMenuId());
    copy.setClassName(source.getClassName());
    copy.setTeacherId(user.id());
    copy.setCreatedBy(user.id());
    copy.setPassingMarks(source.getPassingMarks());
    copy.setPassingPercent(source.getPassingPercent());
    copy.setDurationMinutes(source.getDurationMinutes());
    copy.setNegativeMarking(source.isNegativeMarking());
    copy.setNegativeMarks(source.getNegativeMarks());
    copy.setMaxAttempts(source.getMaxAttempts());
    copy.setShuffleQuestions(source.isShuffleQuestions());
    copy.setShuffleAnswers(source.isShuffleAnswers());
    copy.setShowCorrectAnswers(source.isShowCorrectAnswers());
    copy.setStartAt(source.getStartAt());
    copy.setEndAt(source.getEndAt());
    copy.setStatus(TestStatus.DRAFT);
    copy.setTotalQuestions(source.getTotalQuestions());
    copy.setTotalMarks(source.getTotalMarks());
    for (TestQuestion question : source.getQuestions()) {
      copy.getQuestions().add(copyQuestion(copy, question));
    }
    return detail(user, tests.save(copy), true);
  }

  @Transactional
  public TestDetail publish(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    if (test.getQuestions().isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Add at least one question before publishing");
    }
    requirePassingRule(test.getPassingMarks(), test.getPassingPercent());
    test.setStatus(TestStatus.PUBLISHED);
    test.setUpdatedAt(Instant.now());
    return detail(user, test, true);
  }

  @Transactional
  public TestDetail give(AuthenticatedUser user, UUID id, GiveTestRequest request) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    if (test.getStatus() == TestStatus.CLOSED) {
      throw new ApiException(HttpStatus.CONFLICT, "This test is closed");
    }
    if (test.getQuestions().isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Add at least one question before giving the test");
    }
    String className = request.className() == null ? "" : request.className().trim();
    if (request.menuId() == null || className.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the standard or class that should receive this test");
    }
    requirePassingRule(test.getPassingMarks(), test.getPassingPercent());
    test.setMenuId(request.menuId());
    test.setClassName(className.length() > 1000 ? className.substring(0, 1000) : className);
    if (test.getStatus() == TestStatus.DRAFT) {
      test.setStatus(TestStatus.PUBLISHED);
    }
    test.setUpdatedAt(Instant.now());
    return detail(user, test, true);
  }

  @Transactional
  public TestDetail unpublish(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    if (attempts.countByTestId(id) > 0) {
      throw new ApiException(HttpStatus.CONFLICT, "Students have already opened this test");
    }
    test.setStatus(TestStatus.DRAFT);
    test.setUpdatedAt(Instant.now());
    return detail(user, test, true);
  }

  @Transactional
  public TestDetail close(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    test.setStatus(TestStatus.CLOSED);
    test.setUpdatedAt(Instant.now());
    return detail(user, test, true);
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    if (attempts.countByTestId(id) > 0) {
      throw new ApiException(HttpStatus.CONFLICT, "Students have already opened this test");
    }
    tests.delete(test);
  }

  @Transactional
  public TakeView start(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    if (test.getStatus() != TestStatus.PUBLISHED) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This test is not published");
    }
    Instant now = Instant.now();
    if (now.isBefore(test.getStartAt()) || now.isAfter(test.getEndAt())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This test is not open");
    }
    List<StudentTest> mine = attempts.findByTestIdAndStudentIdOrderByAttemptNumberDesc(id, user.id());
    StudentTest open = mine.stream().filter(row -> row.getStatus() == AttemptStatus.IN_PROGRESS).findFirst().orElse(null);
    if (open != null) {
      if (!now.isAfter(open.getExpiresAt())) {
        return takeView(test, open);
      }
      finish(test, open, now);
      mine = attempts.findByTestIdAndStudentIdOrderByAttemptNumberDesc(id, user.id());
    }
    long finished = mine.stream().filter(row -> row.getStatus() != AttemptStatus.IN_PROGRESS).count();
    if (finished >= test.getMaxAttempts()) {
      throw new ApiException(HttpStatus.CONFLICT, "You have used every attempt for this test");
    }
    StudentTest attempt = new StudentTest();
    attempt.setTestId(test.getId());
    attempt.setStudentId(user.id());
    attempt.setStudentName(user.fullName() == null || user.fullName().isBlank() ? "Student" : user.fullName());
    attempt.setAttemptNumber((int) finished + 1);
    attempt.setStartedAt(now);
    Instant expires = now.plus(test.getDurationMinutes(), ChronoUnit.MINUTES);
    attempt.setExpiresAt(expires.isBefore(test.getEndAt()) ? expires : test.getEndAt());
    attempt.setTotalMarks(test.getTotalMarks());
    attempt.setStatus(AttemptStatus.IN_PROGRESS);
    for (TestQuestion question : test.getQuestions()) {
      StudentAnswer answer = new StudentAnswer();
      answer.setStudentTest(attempt);
      answer.setQuestionId(question.getId());
      answer.setEvaluationStatus(AnswerEvaluation.PENDING);
      attempt.getAnswers().add(answer);
    }
    return takeView(test, attempts.save(attempt));
  }

  @Transactional
  public TakeView saveAnswers(AuthenticatedUser user, UUID id, SaveAnswersRequest request) {
    StudentTest attempt = openAttempt(user, id);
    CoachingTest test = load(id);
    if (Instant.now().isAfter(attempt.getExpiresAt())) {
      finish(test, attempt, Instant.now());
      throw new ApiException(HttpStatus.CONFLICT, "Time is up. The test was submitted.");
    }
    applyAnswers(test, attempt, request == null ? List.of() : request.answers());
    return takeView(test, attempt);
  }

  @Transactional
  public AttemptResult submit(AuthenticatedUser user, UUID id) {
    StudentTest attempt = openAttempt(user, id);
    CoachingTest test = load(id);
    return finish(test, attempt, Instant.now());
  }

  public AttemptResult myResult(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    StudentTest attempt = attempts.findByTestIdAndStudentIdOrderByAttemptNumberDesc(id, user.id()).stream()
        .filter(row -> row.getStatus() != AttemptStatus.IN_PROGRESS)
        .findFirst()
        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "You have not submitted this test"));
    boolean reveal = test.isShowCorrectAnswers() || staff(user, test);
    return result(test, attempt, reveal);
  }

  public AnalyticsView analytics(AuthenticatedUser user, UUID id) {
    CoachingTest test = load(id);
    requireStaff(user, test.getCourseId());
    Map<UUID, StudentTest> latest = new LinkedHashMap<>();
    for (StudentTest row : attempts.findByTestIdOrderBySubmittedAtDesc(id)) {
      latest.merge(row.getStudentId(), row, (left, right) -> left.getAttemptNumber() >= right.getAttemptNumber() ? left : right);
    }
    List<AttemptResult> rows = new ArrayList<>();
    for (StudentTest row : latest.values()) {
      rows.add(result(test, row, true));
    }
    try {
      List<UUID> missing = academic.recipients(test.getCourseId()).stream().filter(studentId -> !latest.containsKey(studentId)).toList();
      Map<UUID, String> names = new HashMap<>();
      if (!missing.isEmpty()) {
        for (UserInfo info : identity.lookup(missing)) {
          names.put(info.id(), info.fullName());
        }
      }
      for (UUID studentId : missing) {
        rows.add(new AttemptResult(
            null,
            studentId,
            names.getOrDefault(studentId, "Student"),
            0,
            test.getTotalMarks(),
            BigDecimal.ZERO,
            BigDecimal.ZERO,
            "NOT STARTED",
            "NOT_STARTED",
            0,
            0,
            test.getQuestions().size(),
            null,
            List.of(),
            List.of()));
      }
    } catch (RuntimeException ignored) {
      // The class list is optional. Submitted rows still show.
    }
    rows.sort(Comparator
        .comparingInt((AttemptResult row) -> switch (row.status()) {
          case "EVALUATED", "SUBMITTED" -> 0;
          case "IN_PROGRESS" -> 1;
          default -> 2;
        })
        .thenComparing(row -> row.studentName() == null ? "" : row.studentName(), String.CASE_INSENSITIVE_ORDER));
    BigDecimal highest = null;
    BigDecimal lowest = null;
    BigDecimal sum = BigDecimal.ZERO;
    int scored = 0;
    int passed = 0;
    for (AttemptResult row : rows) {
      if (!"EVALUATED".equals(row.status()) || row.obtainedMarks() == null) {
        continue;
      }
      scored++;
      sum = sum.add(row.obtainedMarks());
      highest = highest == null || row.obtainedMarks().compareTo(highest) > 0 ? row.obtainedMarks() : highest;
      lowest = lowest == null || row.obtainedMarks().compareTo(lowest) < 0 ? row.obtainedMarks() : lowest;
      if ("PASS".equals(row.result())) {
        passed++;
      }
    }
    BigDecimal average = scored == 0 ? BigDecimal.ZERO : sum.divide(BigDecimal.valueOf(scored), 2, RoundingMode.HALF_UP);
    BigDecimal passPercent = scored == 0 ? BigDecimal.ZERO : BigDecimal.valueOf(passed * 100.0 / scored).setScale(2, RoundingMode.HALF_UP);
    int notAttempted = (int) rows.stream().filter(row -> "NOT_STARTED".equals(row.status())).count();
    int attempted = rows.size() - notAttempted;
    return new AnalyticsView(attempted, notAttempted, highest, lowest, average, passPercent, rows);
  }

  @Transactional
  public AttemptResult grade(AuthenticatedUser user, UUID testId, UUID answerId, GradeRequest request) {
    CoachingTest test = load(testId);
    requireStaff(user, test.getCourseId());
    StudentAnswer answer = answers.findById(answerId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Answer not found"));
    StudentTest attempt = answer.getStudentTest();
    if (!attempt.getTestId().equals(testId) || attempt.getStatus() == AttemptStatus.IN_PROGRESS) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "That answer is not ready for marking");
    }
    TestQuestion question = question(test, answer.getQuestionId());
    if (question.getAnswerType() != AnswerType.TEXTAREA || question.getEvaluationMode() != EvaluationMode.MANUAL) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Only a descriptive answer needs teacher marks");
    }
    if (request.marks().compareTo(BigDecimal.ZERO) < 0 || request.marks().compareTo(question.getMarks()) > 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Marks must be between 0 and the question marks");
    }
    answer.setObtainedMarks(request.marks());
    answer.setTeacherComment(blankToNull(request.comment()));
    answer.setEvaluationStatus(AnswerEvaluation.SCORED);
    rescore(test, attempt);
    return result(test, attempt, true);
  }

  private AttemptResult finish(CoachingTest test, StudentTest attempt, Instant now) {
    if (attempt.getStatus() != AttemptStatus.IN_PROGRESS) {
      return result(test, attempt, test.isShowCorrectAnswers());
    }
    attempt.setSubmittedAt(now);
    rescore(test, attempt);
    return result(test, attempt, true);
  }

  private void rescore(CoachingTest test, StudentTest attempt) {
    BigDecimal obtained = BigDecimal.ZERO;
    boolean pending = false;
    for (TestQuestion question : test.getQuestions()) {
      StudentAnswer answer = answerFor(attempt, question.getId());
      if (question.getAnswerType() == AnswerType.TEXTAREA && question.getEvaluationMode() == EvaluationMode.MANUAL) {
        if (answer.getObtainedMarks() == null) {
          pending = true;
          answer.setEvaluationStatus(AnswerEvaluation.PENDING);
          continue;
        }
        answer.setEvaluationStatus(AnswerEvaluation.SCORED);
        obtained = obtained.add(answer.getObtainedMarks());
        continue;
      }
      BigDecimal marks = score(test, question, answer.getSelectedAnswer());
      answer.setObtainedMarks(marks);
      answer.setEvaluationStatus(AnswerEvaluation.SCORED);
      obtained = obtained.add(marks);
    }
    attempt.setObtainedMarks(obtained);
    attempt.setStatus(pending ? AttemptStatus.SUBMITTED : AttemptStatus.EVALUATED);
    if (attempt.getSubmittedAt() == null) {
      attempt.setSubmittedAt(Instant.now());
    }
  }

  private BigDecimal score(CoachingTest test, TestQuestion question, String raw) {
    if (question.getAnswerType() == AnswerType.TEXTAREA) {
      String given = raw == null ? "" : raw.trim();
      if (given.isEmpty()) {
        return BigDecimal.ZERO;
      }
      String expected = question.getModelAnswer() == null ? "" : question.getModelAnswer().trim();
      return given.equalsIgnoreCase(expected) ? question.getMarks() : wrong(test);
    }
    Set<UUID> selected = parseIds(raw);
    if (selected.isEmpty()) {
      return BigDecimal.ZERO;
    }
    Set<UUID> correct = new LinkedHashSet<>();
    for (QuestionOption option : question.getOptions()) {
      if (option.isCorrect()) {
        correct.add(option.getId());
      }
    }
    return selected.equals(correct) ? question.getMarks() : wrong(test);
  }

  private BigDecimal wrong(CoachingTest test) {
    if (!test.isNegativeMarking() || test.getNegativeMarks() == null) {
      return BigDecimal.ZERO;
    }
    return test.getNegativeMarks().negate();
  }

  private void applyAnswers(CoachingTest test, StudentTest attempt, List<AnswerInput> incoming) {
    if (incoming == null) {
      return;
    }
    for (AnswerInput input : incoming) {
      question(test, input.questionId());
      StudentAnswer answer = answerFor(attempt, input.questionId());
      String value = input.answer() == null ? "" : input.answer().trim();
      answer.setSelectedAnswer(value.isEmpty() ? null : value);
    }
  }

  private StudentTest openAttempt(AuthenticatedUser user, UUID testId) {
    return attempts.findFirstByTestIdAndStudentIdAndStatusOrderByAttemptNumberDesc(testId, user.id(), AttemptStatus.IN_PROGRESS)
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Start the test before saving answers"));
  }

  private void apply(CoachingTest test, SaveTestRequest request, SubjectInfo subject) {
    if (request.durationMinutes() < 1 || request.durationMinutes() > 300) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Duration must be between 1 and 300 minutes");
    }
    if (request.maxAttempts() < 1 || request.maxAttempts() > 10) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Attempts must be between 1 and 10");
    }
    if (!request.endAt().isAfter(request.startAt())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "End time must be after the start time");
    }
    if (request.startAt().isBefore(subject.courseStart()) || request.endAt().isAfter(subject.courseEnd())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "The test window must sit inside the course start and end");
    }
    BigDecimal negative = request.negativeMarks() == null ? BigDecimal.ZERO : request.negativeMarks();
    if (request.negativeMarking() && negative.compareTo(BigDecimal.ZERO) <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter negative marks greater than zero");
    }
    List<QuestionInput> incoming = request.questions() == null ? List.of() : request.questions();
    if (request.publish()) {
      if (incoming.isEmpty()) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Add at least one question before publishing");
      }
      requirePassingRule(request.passingMarks(), request.passingPercent());
    }
    String className = request.className() == null ? "" : request.className().trim();
    if (request.menuId() == null || className.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the standard or class for this test");
    }
    test.setMenuId(request.menuId());
    test.setClassName(className.length() > 1000 ? className.substring(0, 1000) : className);
    test.setName(trimName(request.name()));
    test.setDescription(blankToNull(request.description()));
    test.setPassingMarks(request.passingMarks());
    test.setPassingPercent(request.passingPercent());
    test.setDurationMinutes(request.durationMinutes());
    test.setNegativeMarking(request.negativeMarking());
    test.setNegativeMarks(request.negativeMarking() ? negative : BigDecimal.ZERO);
    test.setMaxAttempts(request.maxAttempts());
    test.setShuffleQuestions(request.shuffleQuestions());
    test.setShuffleAnswers(request.shuffleAnswers());
    test.setShowCorrectAnswers(request.showCorrectAnswers());
    test.setStartAt(request.startAt());
    test.setEndAt(request.endAt());
    test.setStatus(request.publish() ? TestStatus.PUBLISHED : TestStatus.DRAFT);
    test.setUpdatedAt(Instant.now());
    BigDecimal total = BigDecimal.ZERO;
    int order = 0;
    for (QuestionInput item : incoming) {
      TestQuestion question = buildQuestion(test, item, order++, request.publish());
      total = total.add(question.getMarks());
      test.getQuestions().add(question);
    }
    test.setTotalQuestions(incoming.size());
    test.setTotalMarks(total);
  }

  private TestQuestion buildQuestion(CoachingTest test, QuestionInput item, int order, boolean requireRight) {
    AnswerType type = parseType(item.answerType());
    if (item.marks() == null || item.marks().compareTo(BigDecimal.ZERO) <= 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Marks must be greater than zero");
    }
    String text = item.text() == null ? "" : item.text().trim();
    if (text.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Question cannot be blank");
    }
    String right = blankToNull(item.modelAnswer());
    TestQuestion question = new TestQuestion();
    question.setTest(test);
    question.setQuestionText(text.length() > 4000 ? text.substring(0, 4000) : text);
    question.setAnswerType(type);
    question.setMarks(item.marks());
    question.setQuestionOrder(order);
    question.setModelAnswer(right);
    question.setEvaluationMode(EvaluationMode.AUTO);
    if (type == AnswerType.TEXTAREA) {
      if (requireRight && right == null) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Enter the right answer");
      }
      return question;
    }
    List<String> values = new ArrayList<>();
    List<Boolean> flags = new ArrayList<>();
    Set<String> seen = new HashSet<>();
    for (OptionInput option : item.options() == null ? List.<OptionInput>of() : item.options()) {
      String value = option.value() == null ? "" : option.value().trim();
      if (value.isEmpty()) {
        continue;
      }
      String key = value.toLowerCase(Locale.ROOT);
      if (!seen.add(key)) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Each option must be different");
      }
      values.add(value);
      flags.add(false);
    }
    if (values.size() < 2) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Add at least two options");
    }
    if (right != null) {
      Set<String> expected = new HashSet<>();
      for (String part : right.split("[,\n]")) {
        String value = part.trim().toLowerCase(Locale.ROOT);
        if (!value.isEmpty()) {
          expected.add(value);
        }
      }
      for (int i = 0; i < values.size(); i++) {
        if (expected.contains(values.get(i).toLowerCase(Locale.ROOT))) {
          flags.set(i, true);
        }
      }
    }
    long correct = flags.stream().filter(flag -> flag).count();
    if (requireRight && correct < 1) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a right answer that matches one of the options");
    }
    if (type != AnswerType.CHECKBOX && correct > 1) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter one right answer for this question");
    }
    for (int i = 0; i < values.size(); i++) {
      QuestionOption option = new QuestionOption();
      option.setQuestion(question);
      option.setOptionValue(values.get(i));
      option.setCorrect(flags.get(i));
      option.setOptionOrder(i);
      question.getOptions().add(option);
    }
    return question;
  }

  private TestQuestion copyQuestion(CoachingTest test, TestQuestion source) {
    TestQuestion question = new TestQuestion();
    question.setTest(test);
    question.setQuestionText(source.getQuestionText());
    question.setAnswerType(source.getAnswerType());
    question.setMarks(source.getMarks());
    question.setQuestionOrder(source.getQuestionOrder());
    question.setEvaluationMode(source.getEvaluationMode());
    question.setModelAnswer(source.getModelAnswer());
    for (QuestionOption sourceOption : source.getOptions()) {
      QuestionOption option = new QuestionOption();
      option.setQuestion(question);
      option.setOptionValue(sourceOption.getOptionValue());
      option.setCorrect(sourceOption.isCorrect());
      option.setOptionOrder(sourceOption.getOptionOrder());
      question.getOptions().add(option);
    }
    return question;
  }

  private TakeView takeView(CoachingTest test, StudentTest attempt) {
    List<QuestionView> questions = questions(test, false);
    if (test.isShuffleQuestions()) {
      questions = new ArrayList<>(questions);
      Collections.shuffle(questions, new Random(attempt.getId().getMostSignificantBits()));
    }
    if (test.isShuffleAnswers()) {
      List<QuestionView> shuffled = new ArrayList<>();
      for (QuestionView question : questions) {
        List<OptionView> options = new ArrayList<>(question.options());
        Collections.shuffle(options, new Random(attempt.getId().getLeastSignificantBits() ^ question.id().getMostSignificantBits()));
        shuffled.add(new QuestionView(question.id(), question.text(), question.answerType(), question.marks(), question.evaluationMode(), null, question.order(), options));
      }
      questions = shuffled;
    }
    TestDetail body = detail(null, test, false);
    TestDetail shown = new TestDetail(
        body.id(), body.name(), body.description(), body.courseId(), body.courseTitle(), body.subjectId(), body.subjectTitle(),
        body.menuId(), body.className(), body.teacherId(), body.questionCount(), body.totalMarks(), body.passingMarks(), body.passingPercent(), body.durationMinutes(),
        body.negativeMarking(), body.negativeMarks(), body.maxAttempts(), body.shuffleQuestions(), body.shuffleAnswers(),
        body.showCorrectAnswers(), body.startAt(), body.endAt(), body.status(), attempt.getStatus().name(), questions);
    return new TakeView(attempt.getId(), attempt.getExpiresAt(), attempt.getStatus().name(), shown, saved(attempt));
  }

  private AttemptResult result(CoachingTest test, StudentTest attempt, boolean reveal) {
    int correct = 0;
    int wrong = 0;
    int unanswered = 0;
    for (TestQuestion question : test.getQuestions()) {
      StudentAnswer answer = answerFor(attempt, question.getId());
      if (answer.getSelectedAnswer() == null || answer.getSelectedAnswer().isBlank()) {
        unanswered++;
      } else if (answer.getObtainedMarks() != null && answer.getObtainedMarks().compareTo(BigDecimal.ZERO) > 0) {
        correct++;
      } else if (answer.getEvaluationStatus() == AnswerEvaluation.SCORED) {
        wrong++;
      }
    }
    BigDecimal obtained = attempt.getObtainedMarks() == null ? BigDecimal.ZERO : attempt.getObtainedMarks();
    BigDecimal percentage = test.getTotalMarks().compareTo(BigDecimal.ZERO) == 0
        ? BigDecimal.ZERO
        : obtained.multiply(BigDecimal.valueOf(100)).divide(test.getTotalMarks(), 2, RoundingMode.HALF_UP);
    String outcome = "PENDING";
    if (attempt.getStatus() == AttemptStatus.EVALUATED) {
      outcome = passed(test, obtained, percentage) ? "PASS" : "FAIL";
    }
    return new AttemptResult(
        attempt.getId(),
        attempt.getStudentId(),
        attempt.getStudentName(),
        attempt.getAttemptNumber(),
        test.getTotalMarks(),
        attempt.getObtainedMarks(),
        percentage,
        outcome,
        attempt.getStatus().name(),
        correct,
        wrong,
        unanswered,
        attempt.getSubmittedAt(),
        saved(attempt),
        questions(test, reveal));
  }

  private boolean passed(CoachingTest test, BigDecimal obtained, BigDecimal percentage) {
    if (test.getPassingMarks() != null) {
      return obtained.compareTo(test.getPassingMarks()) >= 0;
    }
    if (test.getPassingPercent() != null) {
      return percentage.compareTo(test.getPassingPercent()) >= 0;
    }
    return false;
  }

  private TestSummary summary(AuthenticatedUser user, CoachingTest test, Map<UUID, String> courses, Map<UUID, String> subjects) {
    String myStatus = "NOT_STARTED";
    BigDecimal obtained = null;
    List<StudentTest> mine = attempts.findByTestIdAndStudentIdOrderByAttemptNumberDesc(test.getId(), user.id());
    if (!mine.isEmpty()) {
      myStatus = mine.get(0).getStatus().name();
      obtained = mine.get(0).getObtainedMarks();
    }
    return new TestSummary(
        test.getId(),
        test.getName(),
        test.getCourseId(),
        courses.computeIfAbsent(test.getCourseId(), id -> academic.course(id).title()),
        test.getSubjectId(),
        subjects.computeIfAbsent(test.getSubjectId(), id -> academic.subject(id).title()),
        test.getMenuId(),
        test.getClassName(),
        test.getTotalQuestions(),
        test.getTotalMarks(),
        test.getStatus().name(),
        test.getStartAt(),
        test.getEndAt(),
        myStatus,
        obtained);
  }

  private TestDetail detail(AuthenticatedUser user, CoachingTest test, boolean reveal) {
    String myStatus = null;
    if (user != null && user.role() == Role.STUDENT) {
      List<StudentTest> mine = attempts.findByTestIdAndStudentIdOrderByAttemptNumberDesc(test.getId(), user.id());
      myStatus = mine.isEmpty() ? "NOT_STARTED" : mine.get(0).getStatus().name();
    }
    SubjectInfo subject = academic.subject(test.getSubjectId());
    return new TestDetail(
        test.getId(),
        test.getName(),
        test.getDescription(),
        test.getCourseId(),
        subject.courseTitle(),
        test.getSubjectId(),
        subject.title(),
        test.getMenuId(),
        test.getClassName(),
        test.getTeacherId(),
        test.getTotalQuestions(),
        test.getTotalMarks(),
        test.getPassingMarks(),
        test.getPassingPercent(),
        test.getDurationMinutes(),
        test.isNegativeMarking(),
        test.getNegativeMarks(),
        test.getMaxAttempts(),
        test.isShuffleQuestions(),
        test.isShuffleAnswers(),
        test.isShowCorrectAnswers(),
        test.getStartAt(),
        test.getEndAt(),
        test.getStatus().name(),
        myStatus,
        questions(test, reveal));
  }

  private List<QuestionView> questions(CoachingTest test, boolean reveal) {
    List<QuestionView> views = new ArrayList<>();
    for (TestQuestion question : test.getQuestions()) {
      List<OptionView> options = new ArrayList<>();
      for (QuestionOption option : question.getOptions()) {
        options.add(new OptionView(option.getId(), option.getOptionValue(), reveal ? option.isCorrect() : null));
      }
      views.add(new QuestionView(
          question.getId(),
          question.getQuestionText(),
          question.getAnswerType().name(),
          question.getMarks(),
          question.getEvaluationMode().name(),
          reveal ? question.getModelAnswer() : null,
          question.getQuestionOrder(),
          options));
    }
    return views;
  }

  private List<SavedAnswerView> saved(StudentTest attempt) {
    return attempt.getAnswers().stream()
        .map(answer -> new SavedAnswerView(answer.getId(), answer.getQuestionId(), answer.getSelectedAnswer(), answer.getObtainedMarks(), answer.getEvaluationStatus().name(), answer.getTeacherComment()))
        .toList();
  }

  private StudentAnswer answerFor(StudentTest attempt, UUID questionId) {
    return attempt.getAnswers().stream()
        .filter(answer -> answer.getQuestionId().equals(questionId))
        .findFirst()
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "That question is not part of this test"));
  }

  private TestQuestion question(CoachingTest test, UUID id) {
    return test.getQuestions().stream()
        .filter(question -> question.getId().equals(id))
        .findFirst()
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "That question is not part of this test"));
  }

  private Set<UUID> parseIds(String raw) {
    Set<UUID> ids = new LinkedHashSet<>();
    if (raw == null || raw.isBlank()) {
      return ids;
    }
    for (String part : raw.split("\n")) {
      String value = part.trim();
      if (value.isEmpty()) {
        continue;
      }
      try {
        ids.add(UUID.fromString(value));
      } catch (IllegalArgumentException ex) {
        return Set.of();
      }
    }
    return ids;
  }

  private void requirePassingRule(BigDecimal marks, BigDecimal percent) {
    boolean marksOk = marks != null && marks.compareTo(BigDecimal.ZERO) > 0;
    boolean percentOk = percent != null && percent.compareTo(BigDecimal.ZERO) > 0 && percent.compareTo(BigDecimal.valueOf(100)) <= 0;
    if (!marksOk && !percentOk) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter passing marks or a passing percentage");
    }
  }

  private CoachingTest load(UUID id) {
    return tests.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Test not found"));
  }

  private void requireStaff(AuthenticatedUser user, UUID courseId) {
    if (!staff(user, courseId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot change tests for this course");
    }
  }

  private boolean staff(AuthenticatedUser user, CoachingTest test) {
    return staff(user, test.getCourseId());
  }

  private boolean staff(AuthenticatedUser user, UUID courseId) {
    if (user.role().isAdmin()) {
      return true;
    }
    return user.role() == Role.TEACHER && academic.access(courseId, user.id(), user.role()).state() == AccessState.ACTIVE;
  }

  private void ensureVisible(AuthenticatedUser user, UUID courseId) {
    if (!visible(user, courseId)) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot open this test");
    }
  }

  private boolean visible(AuthenticatedUser user, UUID courseId) {
    if (user.role().isAdmin()) {
      return true;
    }
    AccessState state = academic.access(courseId, user.id(), user.role()).state();
    return user.role() == Role.TEACHER ? state == AccessState.ACTIVE : state.enrolled();
  }

  private TestStatus parseStatus(String raw) {
    try {
      return TestStatus.valueOf(raw.trim().toUpperCase(Locale.ROOT));
    } catch (IllegalArgumentException ex) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Unknown test status");
    }
  }

  private AnswerType parseType(String raw) {
    if (raw == null || raw.isBlank()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Answer type is mandatory");
    }
    try {
      return AnswerType.valueOf(raw.trim().toUpperCase(Locale.ROOT));
    } catch (IllegalArgumentException ex) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Answer type is mandatory");
    }
  }

  private String trimName(String name) {
    String value = name == null ? "" : name.trim();
    if (value.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a test name");
    }
    return value.length() > 255 ? value.substring(0, 255) : value;
  }

  private String blankToNull(String value) {
    if (value == null || value.isBlank()) {
      return null;
    }
    String trimmed = value.trim();
    return trimmed.length() > 4000 ? trimmed.substring(0, 4000) : trimmed;
  }
}
