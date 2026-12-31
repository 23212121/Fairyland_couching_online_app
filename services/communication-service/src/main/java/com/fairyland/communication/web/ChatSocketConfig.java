package com.fairyland.communication.web;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.security.AuthHeaders;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.communication.service.ChatHub;
import com.fairyland.communication.service.ChatService;
import com.fairyland.communication.service.DirectChatHub;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Map;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.http.server.ServletServerHttpRequest;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import org.springframework.web.socket.server.HandshakeInterceptor;

@Configuration
@EnableWebSocket
class ChatSocketConfig implements WebSocketConfigurer {
  private final ChatSocketHandler handler;

  @Autowired
  ChatSocketConfig(ChatSocketHandler handler) {
    this.handler = handler;
  }

  @Override
  public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
    registry.addHandler(handler, "/ws/chat").addInterceptors(new UserHandshakeInterceptor()).setAllowedOriginPatterns("*");
  }
}

class UserHandshakeInterceptor implements HandshakeInterceptor {
  @Override
  public boolean beforeHandshake(ServerHttpRequest request, ServerHttpResponse response, WebSocketHandler wsHandler, Map<String, Object> attributes) {
    if (request instanceof ServletServerHttpRequest servlet) {
      Object user = servlet.getServletRequest().getAttribute(AuthHeaders.USER_ATTR);
      if (user instanceof AuthenticatedUser authenticated) {
        attributes.put(AuthHeaders.USER_ATTR, authenticated);
        return true;
      }
    }
    return false;
  }

  @Override
  public void afterHandshake(ServerHttpRequest request, ServerHttpResponse response, WebSocketHandler wsHandler, Exception exception) {}
}

@Component
class ChatSocketHandler extends TextWebSocketHandler {
  private final ChatService chat;
  private final ChatHub hub;
  private final DirectChatHub directHub;
  private final ObjectMapper objectMapper;

  @Autowired
  ChatSocketHandler(ChatService chat, ChatHub hub, DirectChatHub directHub, ObjectMapper objectMapper) {
    this.chat = chat;
    this.hub = hub;
    this.directHub = directHub;
    this.objectMapper = objectMapper;
  }

  @Override
  public void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
    AuthenticatedUser user = (AuthenticatedUser) session.getAttributes().get(AuthHeaders.USER_ATTR);
    JsonNode node = objectMapper.readTree(message.getPayload());
    String action = node.path("action").asText("");
    if ("inbox".equals(action) && user != null) {
      directHub.join(user.id(), session);
      return;
    }
    if (!node.hasNonNull("courseId")) {
      return;
    }
    var courseId = java.util.UUID.fromString(node.get("courseId").asText());
    if ("join".equals(action)) {
      chat.ensureMember(user, courseId);
      hub.join(courseId, session);
      return;
    }
    if ("message".equals(action)) {
      chat.post(user, courseId, node.path("body").asText(""));
    }
  }

  @Override
  public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
    hub.leave(session);
    directHub.leave(session);
  }
}
