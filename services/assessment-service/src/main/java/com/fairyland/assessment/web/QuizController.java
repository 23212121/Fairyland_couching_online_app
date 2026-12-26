package com.fairyland.assessment.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.assessment.service.QuizService;
import com.fairyland.assessment.service.QuizService.CreateQuizRequest;
import com.fairyland.assessment.service.QuizService.QuizView;
import com.fairyland.assessment.service.QuizService.ResultView;
import com.fairyland.assessment.service.QuizService.SubmitRequest;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/quizzes")
public class QuizController {
  private final QuizService quizzes;

  @Autowired
  public QuizController(QuizService quizzes) {
    this.quizzes = quizzes;
  }

  @GetMapping
  public List<QuizView> list(@RequestParam(required = false) UUID subjectId, HttpServletRequest request) {
    return quizzes.list(CurrentUsers.require(request), subjectId);
  }

  @PostMapping
  public QuizView create(@Valid @RequestBody CreateQuizRequest body, HttpServletRequest request) {
    return quizzes.create(CurrentUsers.require(request), body);
  }

  @GetMapping("/{id}")
  public QuizView get(@PathVariable UUID id, HttpServletRequest request) {
    return quizzes.get(CurrentUsers.require(request), id);
  }

  @DeleteMapping("/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void delete(@PathVariable UUID id, HttpServletRequest request) {
    quizzes.delete(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/start")
  public QuizView start(@PathVariable UUID id, HttpServletRequest request) {
    return quizzes.start(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/submit")
  public QuizView submit(@PathVariable UUID id, @Valid @RequestBody SubmitRequest body, HttpServletRequest request) {
    return quizzes.submit(CurrentUsers.require(request), id, body);
  }

  @GetMapping("/{id}/results")
  public List<ResultView> results(@PathVariable UUID id, HttpServletRequest request) {
    return quizzes.results(CurrentUsers.require(request), id);
  }
}
