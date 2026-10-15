package com.fairyland.communication.service;

import java.io.IOException;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

@Component
public class ChatHub {
  private final ConcurrentHashMap<UUID, Set<WebSocketSession>> rooms = new ConcurrentHashMap<>();
  private final ConcurrentHashMap<String, UUID> sessionRooms = new ConcurrentHashMap<>();

  public void join(UUID courseId, WebSocketSession session) {
    leave(session);
    rooms.computeIfAbsent(courseId, key -> ConcurrentHashMap.newKeySet()).add(session);
    sessionRooms.put(session.getId(), courseId);
  }

  public void leave(WebSocketSession session) {
    UUID courseId = sessionRooms.remove(session.getId());
    if (courseId == null) {
      return;
    }
    Set<WebSocketSession> room = rooms.get(courseId);
    if (room != null) {
      room.remove(session);
    }
  }

  public void broadcast(UUID courseId, String json) {
    Set<WebSocketSession> room = rooms.get(courseId);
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
        // The next history refresh still shows the message.
      }
    }
  }
}
