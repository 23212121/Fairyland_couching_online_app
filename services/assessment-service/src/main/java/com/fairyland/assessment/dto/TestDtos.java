package com.fairyland.assessment.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class TestDtos {
  private TestDtos() {}

  public record OptionInput(@NotBlank String value, boolean correct) {}

  public record QuestionInput(
      @NotBlank String text,
      @NotBlank String answerType,
      @NotNull BigDecimal marks,
      String evaluationMode,
      String modelAnswer,
      @Valid List<OptionInput> options) {}

  public record GiveTestRequest(@NotNull UUID menuId, @NotBlank String className) {}

  public record SaveTestRequest(
      @NotNull UUID subjectId,
      @NotNull UUID menuId,
      @NotBlank String className,
      @NotBlank String name,
      String description,
      BigDecimal passingMarks,
      BigDecimal passingPercent,
      @NotNull Integer durationMinutes,
      boolean negativeMarking,
      BigDecimal negativeMarks,
      @NotNull Integer maxAttempts,
      boolean shuffleQuestions,
      boolean shuffleAnswers,
      boolean showCorrectAnswers,
      @NotNull Instant startAt,
      @NotNull Instant endAt,
      @Valid List<QuestionInput> questions,
      boolean publish) {}

  public record AnswerInput(@NotNull UUID questionId, String answer) {}

  public record SaveAnswersRequest(@Valid List<AnswerInput> answers) {}

  public record GradeRequest(@NotNull BigDecimal marks, String comment) {}

  public record OptionView(UUID id, String value, Boolean correct) {}

  public record QuestionView(
      UUID id,
      String text,
      String answerType,
      BigDecimal marks,
      String evaluationMode,
      String modelAnswer,
      int order,
      List<OptionView> options) {}

  public record SavedAnswerView(UUID answerId, UUID questionId, String answer, BigDecimal obtainedMarks, String evaluationStatus, String teacherComment) {}

  public record TestSummary(
      UUID id,
      String name,
      UUID courseId,
      String courseTitle,
      UUID subjectId,
      String subjectTitle,
      UUID menuId,
      String className,
      int questionCount,
      BigDecimal totalMarks,
      String status,
      Instant startAt,
      Instant endAt,
      String myStatus,
      BigDecimal obtainedMarks) {}

  public record TestDetail(
      UUID id,
      String name,
      String description,
      UUID courseId,
      String courseTitle,
      UUID subjectId,
      String subjectTitle,
      UUID menuId,
      String className,
      UUID teacherId,
      int questionCount,
      BigDecimal totalMarks,
      BigDecimal passingMarks,
      BigDecimal passingPercent,
      int durationMinutes,
      boolean negativeMarking,
      BigDecimal negativeMarks,
      int maxAttempts,
      boolean shuffleQuestions,
      boolean shuffleAnswers,
      boolean showCorrectAnswers,
      Instant startAt,
      Instant endAt,
      String status,
      String myStatus,
      List<QuestionView> questions) {}

  public record TakeView(
      UUID studentTestId,
      Instant expiresAt,
      String status,
      TestDetail test,
      List<SavedAnswerView> answers) {}

  public record AttemptResult(
      UUID studentTestId,
      UUID studentId,
      String studentName,
      int attemptNumber,
      BigDecimal totalMarks,
      BigDecimal obtainedMarks,
      BigDecimal percentage,
      String result,
      String status,
      int correct,
      int wrong,
      int unanswered,
      Instant submittedAt,
      List<SavedAnswerView> answers,
      List<QuestionView> questions) {}

  public record AnalyticsView(
      int attempted,
      int notAttempted,
      BigDecimal highest,
      BigDecimal lowest,
      BigDecimal average,
      BigDecimal passPercent,
      List<AttemptResult> students) {}
}
