package com.fairyland.academic.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class CoachingAssignmentDtos {
  private CoachingAssignmentDtos() {}

  public record CreateRequest(
      @NotBlank String title,
      String instructions,
      UUID classId,
      UUID sectionId,
      UUID subjectId,
      UUID teacherId,
      Integer maxMarks,
      Integer passMarks,
      Instant dueAt,
      UUID courseId,
      UUID catalogSubjectId,
      UUID chapterId) {}

  public record SubmitRequest(String answerText) {}

  public record GradeRequest(@NotNull Integer marks, String feedback) {}

  public record PdfUrlResponse(String url, String fileName, String contentType) {}

  public record AssignmentView(
      UUID id,
      String title,
      String instructions,
      UUID classId,
      String className,
      UUID sectionId,
      String batchName,
      UUID subjectId,
      String subjectName,
      UUID courseId,
      String courseTitle,
      UUID catalogSubjectId,
      UUID teacherId,
      String teacherName,
      int maxMarks,
      int passMarks,
      Instant dueAt,
      String status,
      Instant createdAt,
      int assignedCount,
      int clickedCount,
      int passedCount,
      int failedCount,
      int needsReviewCount,
      String myStatus,
      String myAnswer,
      Integer myMarks,
      String myFeedback,
      String questionPdfFileName,
      String questionPdfUrl,
      String thumbnailFileName,
      String thumbnailUrl,
      String myAnswerPdfFileName,
      String myAnswerPdfUrl,
      UUID chapterId,
      String chapterTitle) {}

  public record SubmissionView(
      UUID id,
      UUID assignmentId,
      String assignmentTitle,
      UUID studentUserId,
      String studentName,
      String answerText,
      String status,
      Integer marks,
      String feedback,
      Instant viewedAt,
      Instant submittedAt,
      Instant gradedAt,
      String answerPdfFileName,
      String answerPdfUrl) {}

  public record ResultView(
      UUID assignmentId,
      String title,
      String batchName,
      String subjectName,
      String courseTitle,
      String teacherName,
      String studentName,
      UUID studentUserId,
      Integer marks,
      int maxMarks,
      String outcome,
      String feedback,
      Instant gradedAt) {}

  public record StudentSummary(int all, int pending, int submitted, int results) {}

  public record StudentHome(
      StudentSummary summary,
      List<AssignmentView> assignments) {}
}
