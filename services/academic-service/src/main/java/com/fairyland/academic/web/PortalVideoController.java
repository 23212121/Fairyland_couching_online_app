package com.fairyland.academic.web;

import com.fairyland.academic.dto.AcademicDtos.PortalUploadMenuResponse;
import com.fairyland.academic.dto.AcademicDtos.PortalVideoResponse;
import com.fairyland.academic.service.PortalVideoService;
import com.fairyland.web.CurrentUsers;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class PortalVideoController {
  private final PortalVideoService portal;

  @Autowired
  public PortalVideoController(PortalVideoService portal) {
    this.portal = portal;
  }

  @GetMapping("/api/portal/videos")
  List<PortalVideoResponse> videos(HttpServletRequest request) {
    return portal.list(CurrentUsers.require(request));
  }

  @GetMapping("/api/portal/upload-menu")
  PortalUploadMenuResponse uploadMenu(HttpServletRequest request) {
    return portal.uploadMenu(CurrentUsers.require(request));
  }
}
