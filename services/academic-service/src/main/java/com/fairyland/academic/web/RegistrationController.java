package com.fairyland.academic.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.dto.RegistrationDtos.RegistrationOptions;
import com.fairyland.academic.dto.RegistrationDtos.RegistrationRequest;
import com.fairyland.academic.dto.RegistrationDtos.RegistrationView;
import com.fairyland.academic.dto.RegistrationDtos.StudentUpdateRequest;
import com.fairyland.academic.service.RegistrationService;
import com.fairyland.academic.service.RegistrationService.Photo;
import com.fairyland.common.api.ApiException;
import com.fairyland.web.CurrentUsers;
import com.fairyland.web.FileResponses;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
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
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

@RestController
@RequestMapping("/api/school")
public class RegistrationController {
  private final RegistrationService registrations;
  private final ObjectMapper mapper;

  @Autowired
  public RegistrationController(RegistrationService registrations, ObjectMapper mapper) {
    this.registrations = registrations;
    this.mapper = mapper;
  }

  @GetMapping("/registration-options")
  public RegistrationOptions options(HttpServletRequest request) {
    return registrations.options(CurrentUsers.require(request));
  }

  @GetMapping("/registrations")
  public List<RegistrationView> list(HttpServletRequest request) {
    return registrations.list(CurrentUsers.require(request));
  }

  @PostMapping("/registrations")
  @ResponseStatus(HttpStatus.CREATED)
  public RegistrationView register(
      @RequestParam("form") String form,
      @RequestParam(value = "photo", required = false) MultipartFile photo,
      HttpServletRequest request) {
    RegistrationRequest body;
    try {
      body = mapper.readValue(form, RegistrationRequest.class);
    } catch (Exception ex) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Check the registration form");
    }
    return registrations.register(CurrentUsers.require(request), body, photo);
  }

  @PutMapping("/registrations/{id}")
  public RegistrationView update(@PathVariable UUID id, @RequestBody StudentUpdateRequest body, HttpServletRequest request) {
    return registrations.update(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/registrations/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void delete(@PathVariable UUID id, HttpServletRequest request) {
    registrations.delete(CurrentUsers.require(request), id);
  }

  @GetMapping("/registrations/{id}/photo")
  public ResponseEntity<StreamingResponseBody> photo(@PathVariable UUID id, HttpServletRequest request) {
    Photo photo = registrations.photo(CurrentUsers.require(request), id);
    return FileResponses.inline(photo.contentType(), photo.stream());
  }
}
