package com.fairyland.communication.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.communication.domain.SupportMessage;
import com.fairyland.communication.repo.SupportMessageRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SupportChatService {
  private final SupportMessageRepository messages;

  @Autowired
  public SupportChatService(SupportMessageRepository messages) {
    this.messages = messages;
  }

  public record SupportView(UUID id, UUID ownerId, UUID senderId, String senderName, boolean fromSupport, String body, Instant sentAt) {}

  public record ThreadView(UUID userId, String userName, String lastMessage, boolean fromSupport, Instant sentAt, boolean direct) {}

  public List<ThreadView> inbox(AuthenticatedUser user) {
    List<SupportMessage> rows;
    if (!staff(user)) {
      rows = messages.findTop400ByOwnerIdOrderBySentAtDesc(user.id());
    } else if (user.role() == Role.TEACHER) {
      rows = messages.findTop400ByPeerIdOrderBySentAtDesc(user.id());
    } else {
      rows = messages.findTop400ByOrderBySentAtDesc().stream()
          .filter(message -> message.getPeerId() == null || user.id().equals(message.getPeerId()))
          .toList();
    }
    Map<String, SupportMessage> latest = new LinkedHashMap<>();
    for (SupportMessage message : rows) {
      latest.putIfAbsent(message.getOwnerId() + ":" + message.getPeerId(), message);
    }
    List<ThreadView> threads = new ArrayList<>();
    for (SupportMessage message : latest.values()) {
      boolean direct = message.getPeerId() != null;
      UUID other = staff(user) ? message.getOwnerId() : message.getPeerId();
      String name = staff(user) ? message.getOwnerName() : (direct ? message.getPeerName() : "Support team");
      if (name == null || name.isBlank()) {
        name = direct ? "Teacher" : "Support team";
      }
      threads.add(new ThreadView(other, name, message.getBody(), message.isFromSupport(), message.getSentAt(), direct));
    }
    threads.sort(Comparator.comparing(ThreadView::sentAt).reversed());
    return threads;
  }

  public List<SupportView> history(AuthenticatedUser user, UUID withUser, boolean direct) {
    Pair pair = pair(user, withUser, direct);
    List<SupportMessage> rows = pair.peerId() == null
        ? messages.findTop200ByOwnerIdAndPeerIdIsNullOrderBySentAtDesc(pair.ownerId())
        : messages.findTop200ByOwnerIdAndPeerIdOrderBySentAtDesc(pair.ownerId(), pair.peerId());
    return rows.stream().sorted(Comparator.comparing(SupportMessage::getSentAt)).map(SupportChatService::toView).toList();
  }

  @Transactional
  public SupportView post(AuthenticatedUser user, UUID withUser, String raw, String ownerNameHint, boolean direct) {
    String body = raw == null ? "" : raw.trim();
    if (body.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Write a message");
    }
    if (body.length() > 2000) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Message is too long");
    }
    Pair pair = pair(user, withUser, direct);
    boolean fromStaff = staff(user) && pair.peerId() != null || (staff(user) && withUser != null && !withUser.equals(user.id()) && !direct);
    String mine = nameOf(user);
    String ownerName = mine;
    String peerName = null;
    if (staff(user) && withUser != null && !withUser.equals(user.id())) {
      String hinted = ownerNameHint == null ? "" : ownerNameHint.trim();
      ownerName = hinted.isEmpty() ? previousOwner(pair) : hinted;
      peerName = direct ? mine : null;
      fromStaff = true;
    } else if (pair.peerId() != null) {
      peerName = previousPeer(pair);
      fromStaff = false;
    }
    SupportMessage message = new SupportMessage();
    message.setOwnerId(pair.ownerId());
    message.setOwnerName(ownerName);
    message.setSenderId(user.id());
    message.setSenderName(fromStaff && !direct ? "Support team" : mine);
    message.setFromSupport(fromStaff);
    message.setPeerId(pair.peerId());
    message.setPeerName(peerName);
    message.setBody(body);
    return toView(messages.save(message));
  }

  private Pair pair(AuthenticatedUser user, UUID withUser, boolean direct) {
    if (staff(user)) {
      if (withUser == null || withUser.equals(user.id())) {
        return new Pair(user.id(), null);
      }
      return new Pair(withUser, direct ? user.id() : null);
    }
    if (withUser == null || withUser.equals(user.id())) {
      return new Pair(user.id(), null);
    }
    return new Pair(user.id(), withUser);
  }

  private String previousOwner(Pair pair) {
    return historyRows(pair).stream().map(SupportMessage::getOwnerName).filter(name -> name != null && !name.isBlank()).findFirst().orElse("Student");
  }

  private String previousPeer(Pair pair) {
    return historyRows(pair).stream()
        .map(message -> message.getPeerName() != null ? message.getPeerName() : message.isFromSupport() ? message.getSenderName() : null)
        .filter(name -> name != null && !name.isBlank() && !"Support team".equals(name))
        .findFirst()
        .orElse("Teacher");
  }

  private List<SupportMessage> historyRows(Pair pair) {
    return pair.peerId() == null
        ? messages.findTop200ByOwnerIdAndPeerIdIsNullOrderBySentAtDesc(pair.ownerId())
        : messages.findTop200ByOwnerIdAndPeerIdOrderBySentAtDesc(pair.ownerId(), pair.peerId());
  }

  private static boolean staff(AuthenticatedUser user) {
    return user.role().isAdmin() || user.role() == Role.TEACHER;
  }

  private static String nameOf(AuthenticatedUser user) {
    return user.fullName() == null || user.fullName().isBlank() ? "Member" : user.fullName();
  }

  private record Pair(UUID ownerId, UUID peerId) {}

  private static SupportView toView(SupportMessage message) {
    return new SupportView(
        message.getId(),
        message.getOwnerId(),
        message.getSenderId(),
        message.getSenderName(),
        message.isFromSupport(),
        message.getBody(),
        message.getSentAt());
  }
}
