package com.fairyland.assessment.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.assessment.domain.AnswerOption;
import com.fairyland.assessment.domain.Attempt;
import com.fairyland.assessment.domain.Question;
import com.fairyland.assessment.domain.Quiz;
import com.fairyland.assessment.repo.AttemptRepository;
import com.fairyland.assessment.repo.QuizRepository;
import com.fairyland.common.AccessState;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.dto.InternalDtos.AccessInfo;
import com.fairyland.common.dto.InternalDtos.SubjectInfo;
import com.fairyland.common.events.DomainEvents.QuizPublishedEvent;
import com.fairyland.common.messaging.EventPublisher;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class QuizService {
  private final QuizRepository quizzes;
  private final AttemptRepository attempts;
  private final AcademicClient academic;
  private final EventPublisher events;

  @Autowired
  public QuizService(QuizRepository quizzes, AttemptRepository attempts, AcademicClient academic, EventPublisher events) {
    this.quizzes = quizzes;
    this.attempts = attempts;
    this.academic = academic;
    this.events = events;
  }

  public record OptionRequest(@NotBlank String text, boolean correct) {}

  public record QuestionRequest(@NotBlank String prompt, @NotEmpty @Valid List<OptionRequest> options) {}

  public record CreateQuizRequest(
      @NotNull UUID subjectId,
      @NotBlank String title,
      @NotNull Integer timeLimitMinutes,
      @NotNull Instant openAt,
      @NotNull Instant closeAt,
      @NotEmpty @Valid List<QuestionRequest> questions) {}

  public record AnswerRequest(@NotNull UUID questionId, @NotNull UUID optionId) {}

  public record SubmitRequest(@NotEmpty @Valid List<AnswerRequest> answers) {}

  public record OptionView(UUID id, String text, Boolean correct) {}

  public record QuestionView(UUID id, String prompt, List<OptionView> options) {}

  public record QuizView(
      UUID id,
      UUID courseId,
      UUID subjectId,
      String title,
      String courseTitle,
      String subjectTitle,
      int timeLimitMinutes,
      Instant openAt,
      Instant closeAt,
      String attemptStatus,
      Integer score,
      Integer total,
      List<QuestionView> questions) {}

  public record ResultView(UUID studentId, String studentName, int score, int total, Instant submittedAt) {}

  public List<QuizView> list(AuthenticatedUser user, UUID subjectId) {
    AccessGuard.requireCoachingAccess(user);
    if (subjectId == null) {
      return quizzes.findAllByOrderByOpenAtAsc().stream()
          .filter(quiz -> canSee(user, quiz.getCourseId()))
          .map(quiz -> view(user, quiz, false))
          .toList();
    }
    SubjectInfo subject = academic.subject(subjectId);
    ensureVisible(user, subject.courseId());
    return quizzes.findBySubjectIdOrderByOpenAtAsc(subjectId).stream()
        .map(quiz -> view(user, quiz, false))
        .toList();
  }

  public QuizView get(AuthenticatedUser user, UUID id) {
    Quiz quiz = load(id);
    ensureVisible(user, quiz.getCourseId());
    return view(user, quiz, staff(user, quiz.getCourseId()));
  }

  @Transactional
  public QuizView create(AuthenticatedUser user, CreateQuizRequest request) {
    SubjectInfo subject = academic.subject(request.subjectId());
    if (!staff(user, subject.courseId())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot create a quiz here");
    }
    if (request.timeLimitMinutes() < 1 || request.timeLimitMinutes() > 180) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Time limit must be between 1 and 180 minutes");
    }
    if (!request.closeAt().isAfter(request.openAt())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Quiz close time must be after the open time");
    }
    if (request.openAt().isBefore(subject.courseStart()) || request.closeAt().isAfter(subject.courseEnd())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Quiz window must sit inside the course start and end");
    }
    Quiz quiz = new Quiz();
    quiz.setCourseId(subject.courseId());
    quiz.setSubjectId(subject.id());
    quiz.setTitle(request.title().trim());
    quiz.setTimeLimitMinutes(request.timeLimitMinutes());
    quiz.setOpenAt(request.openAt());
    quiz.setCloseAt(request.closeAt());
    quiz.setCreatedBy(user.id());
    int qIndex = 0;
    for (QuestionRequest incoming : request.questions()) {
      if (incoming.options().size() < 2) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Each question needs at least two options");
      }
      long correct = incoming.options().stream().filter(OptionRequest::correct).count();
      if (correct != 1) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Mark exactly one correct option");
      }
      Question question = new Question();
      question.setQuiz(quiz);
      question.setPrompt(incoming.prompt().trim());
      question.setSortOrder(qIndex++);
      int oIndex = 0;
      for (OptionRequest optionRequest : incoming.options()) {
        AnswerOption option = new AnswerOption();
        option.setQuestion(question);
        option.setText(optionRequest.text().trim());
        option.setCorrect(optionRequest.correct());
        option.setSortOrder(oIndex++);
        question.getOptions().add(option);
      }
      quiz.getQuestions().add(question);
    }
    quizzes.save(quiz);
    events.publish("quiz.published", new QuizPublishedEvent(quiz.getId(), quiz.getTitle(), quiz.getCourseId(), academic.recipients(quiz.getCourseId())));
    return view(user, quiz, true);
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    Quiz quiz = load(id);
    if (!staff(user, quiz.getCourseId())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot delete this quiz");
    }
    quizzes.delete(quiz);
  }

  @Transactional
  public QuizView start(AuthenticatedUser user, UUID id) {
    if (user.role() != com.fairyland.common.Role.STUDENT) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a student can take a quiz");
    }
    Quiz quiz = load(id);
    AccessInfo access = academic.access(quiz.getCourseId(), user.id(), user.role());
    if (access.state() != AccessState.ACTIVE) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You can take this quiz only while the course is running");
    }
    Instant now = Instant.now();
    if (now.isBefore(quiz.getOpenAt()) || now.isAfter(quiz.getCloseAt())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "This quiz is not open");
    }
    Attempt existing = attempts.findByQuizIdAndStudentId(id, user.id()).orElse(null);
    if (existing != null) {
      if (existing.getSubmittedAt() != null) {
        throw new ApiException(HttpStatus.CONFLICT, "You already took this quiz");
      }
      if (now.isAfter(existing.getExpiresAt())) {
        existing.setScore(0);
        existing.setSubmittedAt(now);
        attempts.save(existing);
        throw new ApiException(HttpStatus.CONFLICT, "You already took this quiz");
      }
      return view(user, quiz, false);
    }
    Attempt attempt = new Attempt();
    attempt.setQuizId(id);
    attempt.setStudentId(user.id());
    attempt.setStudentName(user.fullName() == null ? "Student" : user.fullName());
    attempt.setTotal(quiz.getQuestions().size());
    attempt.setStartedAt(now);
    Instant expires = now.plus(quiz.getTimeLimitMinutes(), ChronoUnit.MINUTES);
    attempt.setExpiresAt(expires.isBefore(quiz.getCloseAt()) ? expires : quiz.getCloseAt());
    attempts.save(attempt);
    return view(user, quiz, false);
  }

  @Transactional
  public QuizView submit(AuthenticatedUser user, UUID id, SubmitRequest request) {
    Quiz quiz = load(id);
    Attempt attempt = attempts.findByQuizIdAndStudentId(id, user.id())
        .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Start the quiz before submitting"));
    if (attempt.getSubmittedAt() != null) {
      throw new ApiException(HttpStatus.CONFLICT, "You already submitted this quiz");
    }
    Instant now = Instant.now();
    int score = 0;
    if (now.isAfter(attempt.getExpiresAt().plusSeconds(15))) {
      score = 0;
    } else {
      for (Question question : quiz.getQuestions()) {
        UUID selected = request.answers().stream()
            .filter(answer -> answer.questionId().equals(question.getId()))
            .map(AnswerRequest::optionId)
            .findFirst()
            .orElse(null);
        boolean right = question.getOptions().stream().anyMatch(option -> option.isCorrect() && option.getId().equals(selected));
        if (right) {
          score++;
        }
      }
    }
    attempt.setScore(score);
    attempt.setTotal(quiz.getQuestions().size());
    attempt.setSubmittedAt(now);
    attempts.save(attempt);
    return view(user, quiz, false);
  }

  public List<ResultView> results(AuthenticatedUser user, UUID id) {
    Quiz quiz = load(id);
    if (!staff(user, quiz.getCourseId())) {
      throw new ApiException(HttpStatus.FORBIDDEN, "You cannot view these results");
    }
    return attempts.findByQuizIdAndSubmittedAtIsNotNullOrderBySubmittedAtDesc(id).stream()
        .map(attempt -> new ResultView(attempt.getStudentId(), attempt.getStudentName(), attempt.getScore(), attempt.getTotal(), attempt.getSubmittedAt()))
        .toList();
  }

  private Quiz load(UUID id) {
    return quizzes.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Quiz not found"));
  }

  private boolean canSee(AuthenticatedUser user, UUID courseId) {
    try {
      ensureVisible(user, courseId);
      return true;
    } catch (ApiException ex) {
      return false;
    }
  }

  private void ensureVisible(AuthenticatedUser user, UUID courseId) {
    AccessInfo access = academic.access(courseId, user.id(), user.role());
    boolean allowed = user.role().isAdmin()
        || (user.role() == com.fairyland.common.Role.TEACHER && access.state() == AccessState.ACTIVE)
        || access.state().enrolled();
    if (!allowed) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Buy this course to see its quizzes");
    }
  }

  private boolean staff(AuthenticatedUser user, UUID courseId) {
    if (user.role().isAdmin()) {
      return true;
    }
    if (user.role() != com.fairyland.common.Role.TEACHER) {
      return false;
    }
    return academic.access(courseId, user.id(), user.role()).state() == AccessState.ACTIVE;
  }

  private QuizView view(AuthenticatedUser user, Quiz quiz, boolean showAnswers) {
    Attempt attempt = user.role() == com.fairyland.common.Role.STUDENT
        ? attempts.findByQuizIdAndStudentId(quiz.getId(), user.id()).orElse(null)
        : null;
    String status = "NOT_STARTED";
    Integer score = null;
    Integer total = null;
    if (attempt != null) {
      status = attempt.getSubmittedAt() == null ? "IN_PROGRESS" : "SUBMITTED";
      if (attempt.getSubmittedAt() != null) {
        score = attempt.getScore();
        total = attempt.getTotal();
      }
    }
    boolean includeQuestions = showAnswers || attempt != null;
    List<QuestionView> questions = new ArrayList<>();
    if (includeQuestions) {
      for (Question question : quiz.getQuestions()) {
        List<OptionView> options = question.getOptions().stream()
            .map(option -> new OptionView(option.getId(), option.getText(), showAnswers ? option.isCorrect() : null))
            .toList();
        questions.add(new QuestionView(question.getId(), question.getPrompt(), options));
      }
    }
    String courseTitle = null;
    String subjectTitle = null;
    try {
      SubjectInfo subject = academic.subject(quiz.getSubjectId());
      courseTitle = subject.courseTitle();
      subjectTitle = subject.title();
    } catch (RuntimeException ignored) {
    }
    return new QuizView(
        quiz.getId(),
        quiz.getCourseId(),
        quiz.getSubjectId(),
        quiz.getTitle(),
        courseTitle,
        subjectTitle,
        quiz.getTimeLimitMinutes(),
        quiz.getOpenAt(),
        quiz.getCloseAt(),
        status,
        score,
        total,
        questions);
  }
}
