package com.fairyland.communication.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.communication.domain.AppNotification;
import com.fairyland.communication.repo.NotificationRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class NoticeService {
  private final NotificationRepository notifications;
  private final EmailService email;
  private final IdentityClient identity;

  @Autowired
  public NoticeService(NotificationRepository notifications, EmailService email, IdentityClient identity) {
    this.notifications = notifications;
    this.email = email;
    this.identity = identity;
  }

  @Transactional
  public void notifyUser(UUID userId, String emailAddress, String type, String referenceId, String title, String body) {
    if (notifications.existsByUserIdAndTypeAndReferenceId(userId, type, referenceId)) {
      return;
    }
    email.send(emailAddress, title, body);
    AppNotification notice = new AppNotification();
    notice.setUserId(userId);
    notice.setType(type);
    notice.setReferenceId(referenceId);
    notice.setTitle(title);
    notice.setBody(body);
    notifications.save(notice);
  }

  @Transactional
  public void notifyMany(List<UUID> userIds, String type, String referenceId, String title, String body) {
    if (userIds == null || userIds.isEmpty()) {
      return;
    }
    List<UserInfo> users = identity.lookup(userIds);
    for (UserInfo user : users) {
      notifyUser(user.id(), user.email(), type, referenceId, title, body);
    }
  }
}
