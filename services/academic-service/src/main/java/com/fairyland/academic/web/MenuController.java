package com.fairyland.academic.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.AppMenu;
import com.fairyland.academic.domain.MenuFile;
import com.fairyland.academic.dto.AcademicDtos.MenuActivityResponse;
import com.fairyland.academic.dto.AcademicDtos.PlayUrlResponse;
import com.fairyland.academic.dto.AcademicDtos.MenuDetailResponse;
import com.fairyland.academic.dto.AcademicDtos.MenuFileResponse;
import com.fairyland.academic.dto.AcademicDtos.MenuResponse;
import com.fairyland.academic.dto.AcademicDtos.SyllabusClassResponse;
import com.fairyland.academic.service.MenuService;
import com.fairyland.web.CurrentUsers;
import com.fairyland.web.FileResponses;
import com.fairyland.web.MediaTypes;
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
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import com.fairyland.academic.dto.AcademicDtos.MenuUpdateRequest;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

@RestController
public class MenuController {
  private final MenuService menus;

  @Autowired
  public MenuController(MenuService menus) {
    this.menus = menus;
  }

  @GetMapping("/api/menus")
  List<MenuResponse> list(
      @RequestParam(required = false) UUID parentId,
      @RequestParam(required = false) String className,
      HttpServletRequest request) {
    CurrentUsers.require(request);
    return menus.list(parentId, className);
  }

  @GetMapping("/api/menus/options")
  List<MenuResponse> options(HttpServletRequest request) {
    CurrentUsers.require(request);
    return menus.options();
  }

  @GetMapping("/api/menus/videos")
  List<MenuFileResponse> videos(HttpServletRequest request) {
    CurrentUsers.require(request);
    return menus.videoLibrary();
  }

  @GetMapping("/api/menus/syllabus")
  List<SyllabusClassResponse> syllabus(HttpServletRequest request) {
    CurrentUsers.require(request);
    return menus.syllabus();
  }

  @GetMapping("/api/menus/{id}")
  MenuDetailResponse open(@PathVariable UUID id, HttpServletRequest request) {
    CurrentUsers.require(request);
    return menus.open(id);
  }

  @GetMapping("/api/menus/{id}/image")
  ResponseEntity<StreamingResponseBody> image(@PathVariable UUID id, HttpServletRequest request) {
    CurrentUsers.require(request);
    AppMenu menu = menus.require(id);
    return FileResponses.inline(menu.getImageContentType(), menus.image(menu));
  }

  @GetMapping("/api/menus/{id}/activity")
  List<MenuActivityResponse> activity(@PathVariable UUID id, HttpServletRequest request) {
    return menus.activity(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/menus")
  MenuResponse create(
      @RequestParam(required = false) UUID parentId,
      @RequestParam String name,
      @RequestParam(required = false) String description,
      @RequestParam(required = false) String className,
      @RequestParam(required = false) String routePath,
      @RequestParam(defaultValue = "true") boolean showDescription,
      @RequestParam(value = "image", required = false) MultipartFile image,
      HttpServletRequest request) {
    return menus.create(
        CurrentUsers.require(request), parentId, name, description, className, routePath, showDescription, image);
  }

  @PutMapping("/api/menus/{id}")
  MenuResponse update(
      @PathVariable UUID id, @RequestBody MenuUpdateRequest body, HttpServletRequest request) {
    return menus.update(CurrentUsers.require(request), id, body);
  }

  @DeleteMapping("/api/menus/{id}")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  void delete(@PathVariable UUID id, HttpServletRequest request) {
    menus.delete(CurrentUsers.require(request), id);
  }

  @PostMapping("/api/menus/{id}/files")
  MenuFileResponse upload(
      @PathVariable UUID id,
      @RequestParam(required = false) String title,
      @RequestParam(required = false) String description,
      @RequestParam("file") MultipartFile file,
      @RequestParam(value = "image", required = false) MultipartFile image,
      HttpServletRequest request) {
    return menus.upload(CurrentUsers.require(request), id, title, description, file, image);
  }

  @GetMapping("/api/menu-files/{id}/image")
  ResponseEntity<StreamingResponseBody> fileImage(@PathVariable UUID id, HttpServletRequest request) {
    CurrentUsers.require(request);
    MenuFile file = menus.requireFile(id);
    return FileResponses.inline(file.getImageContentType(), menus.fileImage(file));
  }

  @GetMapping("/api/menu-files/{id}/file")
  ResponseEntity<StreamingResponseBody> file(@PathVariable UUID id, HttpServletRequest request) {
    MenuFile file = menus.openFile(CurrentUsers.require(request), id);
    if ("VIDEO".equalsIgnoreCase(file.getKind())) {
      String type = MediaTypes.videoContentType(file.getFileName(), file.getContentType());
      return FileResponses.streamMedia(
          request,
          type,
          file.getSizeBytes(),
          () -> menus.stream(file),
          (start, end) -> menus.streamRange(file, start, end));
    }
    return FileResponses.attachment(file.getFileName(), file.getContentType(), file.getSizeBytes(), menus.stream(file));
  }

  @GetMapping("/api/menu-files/{id}/play-url")
  PlayUrlResponse playUrl(@PathVariable UUID id, HttpServletRequest request) {
    return menus.playUrl(CurrentUsers.require(request), id);
  }
}
