package com.fairyland.communication.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.common.FairylandProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Service;

@Service
public class EmailService {
  private static final Logger log = LoggerFactory.getLogger(EmailService.class);
  private final JavaMailSender mailSender;
  private final FairylandProperties properties;
  private final String host;

  @Autowired
  public EmailService(
      ObjectProvider<JavaMailSender> mailSender,
      FairylandProperties properties,
      @Value("${spring.mail.host:}") String host) {
    this.mailSender = mailSender.getIfAvailable();
    this.properties = properties;
    this.host = host;
  }

  public void send(String to, String subject, String body) {
    if (to == null || to.isBlank()) {
      return;
    }
    if (host == null || host.isBlank() || mailSender == null) {
      log.info("Email not sent (SMTP is off). To {} | {}", to, subject);
      return;
    }
    SimpleMailMessage message = new SimpleMailMessage();
    message.setFrom(properties.getMail().getFrom());
    message.setTo(to);
    message.setSubject(subject);
    message.setText(body);
    mailSender.send(message);
  }
}
