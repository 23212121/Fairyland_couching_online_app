package com.fairyland.common.messaging;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.amqp.core.TopicExchange;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.boot.autoconfigure.condition.ConditionalOnClass;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
@ConditionalOnClass(name = "org.springframework.amqp.rabbit.core.RabbitTemplate")
public class FairylandRabbitConfig {
  public static final String EXCHANGE = "fairyland.events";

  @Bean
  public TopicExchange fairylandEvents() {
    return new TopicExchange(EXCHANGE, true, false);
  }

  @Bean
  public EventPublisher eventPublisher(RabbitTemplate rabbitTemplate, ObjectMapper objectMapper) {
    return new EventPublisher(rabbitTemplate, objectMapper);
  }
}
