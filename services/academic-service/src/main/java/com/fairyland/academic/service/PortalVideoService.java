package com.fairyland.academic.service;

import com.fairyland.academic.dto.AcademicDtos.MenuFileResponse;
import com.fairyland.academic.dto.AcademicDtos.PortalUploadMenuResponse;
import com.fairyland.academic.dto.AcademicDtos.PortalVideoResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoGroupResponse;
import com.fairyland.academic.dto.AcademicDtos.VideoLinkResponse;
import com.fairyland.common.security.AuthenticatedUser;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;

@Service
public class PortalVideoService {
  private final MenuService menus;
  private final MaterialService materials;

  public PortalVideoService(MenuService menus, MaterialService materials) {
    this.menus = menus;
    this.materials = materials;
  }

  public PortalUploadMenuResponse uploadMenu(AuthenticatedUser user) {
    UUID menuId = menus.ensurePortalVideoMenu(user);
    return new PortalUploadMenuResponse(menuId, MenuService.PORTAL_VIDEO_MENU_NAME);
  }

  public List<PortalVideoResponse> list(AuthenticatedUser user) {
    List<PortalVideoResponse> rows = new ArrayList<>();
    for (MenuFileResponse file : menus.videoLibrary()) {
      rows.add(
          new PortalVideoResponse(
              "MENU",
              file.id(),
              file.title(),
              file.menuPath(),
              file.fileName(),
              file.contentType(),
              file.sizeBytes(),
              file.createdAt()));
    }
    for (VideoGroupResponse group : materials.links(user)) {
      String place = group.courseTitle() + " · " + group.subjectTitle() + " · " + group.folderName();
      for (VideoLinkResponse video : group.videos()) {
        rows.add(
            new PortalVideoResponse(
                "COURSE",
                video.id(),
                video.name(),
                place,
                video.description(),
                video.contentType(),
                video.sizeBytes(),
                null));
      }
    }
    rows.sort(
        Comparator.comparing(PortalVideoResponse::createdAt, Comparator.nullsLast(Comparator.reverseOrder()))
            .thenComparing(PortalVideoResponse::title, String.CASE_INSENSITIVE_ORDER));
    return rows;
  }
}
