package com.fairyland.assessment.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.assessment.dto.TestDtos.AnalyticsView;
import com.fairyland.assessment.dto.TestDtos.AttemptResult;
import com.fairyland.assessment.dto.TestDtos.GiveTestRequest;
import com.fairyland.assessment.dto.TestDtos.GradeRequest;
import com.fairyland.assessment.dto.TestDtos.SaveAnswersRequest;
import com.fairyland.assessment.dto.TestDtos.SaveTestRequest;
import com.fairyland.assessment.dto.TestDtos.TakeView;
import com.fairyland.assessment.dto.TestDtos.TestDetail;
import com.fairyland.assessment.dto.TestDtos.TestSummary;
import com.fairyland.assessment.service.TestService;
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
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/tests")
public class TestController {
  private final TestService tests;

  @Autowired
  public TestController(TestService tests) {
    this.tests = tests;
  }

  @GetMapping
  public List<TestSummary> list(@RequestParam(required = false) String status, HttpServletRequest request) {
    return tests.list(CurrentUsers.require(request), status);
  }

  @PostMapping
  public TestDetail create(@Valid @RequestBody SaveTestRequest body, HttpServletRequest request) {
    return tests.create(CurrentUsers.require(request), body);
  }

  @GetMapping("/{id}")
  public TestDetail get(@PathVariable UUID id, HttpServletRequest request) {
    return tests.get(CurrentUsers.require(request), id);
  }

  @PutMapping("/{id}")
  public TestDetail update(@PathVariable UUID id, @Valid @RequestBody SaveTestRequest body, HttpServletRequest request) {
    return tests.update(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void delete(@PathVariable UUID id, HttpServletRequest request) {
    tests.delete(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/give")
  public TestDetail give(@PathVariable UUID id, @Valid @RequestBody GiveTestRequest body, HttpServletRequest request) {
    return tests.give(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/{id}/publish")
  public TestDetail publish(@PathVariable UUID id, HttpServletRequest request) {
    return tests.publish(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/unpublish")
  public TestDetail unpublish(@PathVariable UUID id, HttpServletRequest request) {
    return tests.unpublish(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/close")
  public TestDetail close(@PathVariable UUID id, HttpServletRequest request) {
    return tests.close(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/duplicate")
  public TestDetail duplicate(@PathVariable UUID id, HttpServletRequest request) {
    return tests.duplicate(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/start")
  public TakeView start(@PathVariable UUID id, HttpServletRequest request) {
    return tests.start(CurrentUsers.require(request), id);
  }

  @PutMapping("/{id}/answers")
  public TakeView save(@PathVariable UUID id, @Valid @RequestBody SaveAnswersRequest body, HttpServletRequest request) {
    return tests.saveAnswers(CurrentUsers.require(request), id, body);
  }

  @PostMapping("/{id}/submit")
  public AttemptResult submit(@PathVariable UUID id, HttpServletRequest request) {
    return tests.submit(CurrentUsers.require(request), id);
  }

  @GetMapping("/{id}/result")
  public AttemptResult result(@PathVariable UUID id, HttpServletRequest request) {
    return tests.myResult(CurrentUsers.require(request), id);
  }

  @GetMapping("/{id}/analytics")
  public AnalyticsView analytics(@PathVariable UUID id, HttpServletRequest request) {
    return tests.analytics(CurrentUsers.require(request), id);
  }

  @PostMapping("/{id}/answers/{answerId}/grade")
  public AttemptResult grade(@PathVariable UUID id, @PathVariable UUID answerId, @Valid @RequestBody GradeRequest body, HttpServletRequest request) {
    return tests.grade(CurrentUsers.require(request), id, answerId, body);
  }
}
