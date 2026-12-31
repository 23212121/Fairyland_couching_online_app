package com.fairyland.communication.service;

import java.io.IOException;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

@Component
public class DirectChatHub {
  private final ConcurrentHashMap<UUID, Set<WebSocketSession>> users = new ConcurrentHashMap<>();
  private final ConcurrentHashMap<String, UUID> sessions = new ConcurrentHashMap<>();

  public void join(UUID userId, WebSocketSession session) {
    leave(session);
    users.computeIfAbsent(userId, key -> ConcurrentHashMap.newKeySet()).add(session);
    sessions.put(session.getId(), userId);
  }

  public void leave(WebSocketSession session) {
    UUID userId = sessions.remove(session.getId());
    if (userId == null) {
      return;
    }
    Set<WebSocketSession> room = users.get(userId);
    if (room != null) {
      room.remove(session);
    }
  }

  public void notifyUser(UUID userId, String json) {
    Set<WebSocketSession> room = users.get(userId);
    if (room == null) {
      return;
    }
    TextMessage message = new TextMessage(json);
    for (WebSocketSession session : room) {
      if (!session.isOpen()) {
        continue;
      }
      try {
        session.sendMessage(message);
      } catch (IOException ignored) {
      }
    }
  }
}
