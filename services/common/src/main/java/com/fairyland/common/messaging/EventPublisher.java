package com.fairyland.common.messaging;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fairyland.common.api.ApiException;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.http.HttpStatus;

public class EventPublisher {
  private final RabbitTemplate rabbitTemplate;
  private final ObjectMapper objectMapper;

  public EventPublisher(RabbitTemplate rabbitTemplate, ObjectMapper objectMapper) {
    this.rabbitTemplate = rabbitTemplate;
    this.objectMapper = objectMapper;
  }

  public void publish(String routingKey, Object event) {
    try {
      rabbitTemplate.convertAndSend(FairylandRabbitConfig.EXCHANGE, routingKey, objectMapper.writeValueAsString(event));
    } catch (JsonProcessingException ex) {
      throw new ApiException(HttpStatus.INTERNAL_SERVER_ERROR, "Could not publish event");
    }
  }
}
