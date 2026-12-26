package com.fairyland.identity.service;

import com.fairyland.common.FairylandProperties;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Service;

@Service
public class OtpDeliveryService {
  private static final Logger log = LoggerFactory.getLogger(OtpDeliveryService.class);
  private final FairylandProperties properties;
  private final boolean echoOtp;
  private final JavaMailSender mailSender;
  private final String mailHost;
  private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(8)).build();

  public OtpDeliveryService(
      FairylandProperties properties,
      ObjectProvider<JavaMailSender> mailSender,
      @Value("${fairyland.otp.dev-echo:true}") boolean echoOtp,
      @Value("${spring.mail.host:}") String mailHost) {
    this.properties = properties;
    this.mailSender = mailSender.getIfAvailable();
    this.echoOtp = echoOtp;
    this.mailHost = mailHost;
  }

  public boolean echoOtp() {
    return echoOtp;
  }

  public DeliveryResult send(String channel, String destination, String otp) {
    if ("PHONE".equals(channel)) {
      return sendSms(destination, otp);
    }
    return sendEmail(destination, otp);
  }

  private DeliveryResult sendSms(String phone, String otp) {
    String url = properties.getSms() == null ? null : properties.getSms().getUrl();
    String body = "Your Fairyland login OTP is " + otp + ". It expires in 5 minutes.";
    log.info("OTP SMS to {} : {}", phone, otp);
    if (url == null || url.isBlank()) {
      log.info("SMS OTP not sent (SMS_URL is empty).");
      return new DeliveryResult(false, "SMS delivery is not configured on this server.");
    }
    try {
      String token = properties.getSms().getToken() == null ? "" : properties.getSms().getToken();
      HttpRequest request = HttpRequest.newBuilder(URI.create(url))
          .timeout(Duration.ofSeconds(10))
          .header("Content-Type", "application/json")
          .header("Authorization", token.isBlank() ? "" : "Bearer " + token)
          .POST(HttpRequest.BodyPublishers.ofString(
              "{\"to\":\"" + phone + "\",\"message\":\"" + body + "\"}"))
          .build();
      HttpResponse<Void> response = http.send(request, HttpResponse.BodyHandlers.discarding());
      if (response.statusCode() >= 300) {
        log.warn("OTP SMS to {} failed with status {}", phone, response.statusCode());
        return new DeliveryResult(false, "Could not send the SMS OTP.");
      }
      return new DeliveryResult(true, null);
    } catch (Exception ex) {
      log.warn("Could not send OTP SMS to {}: {}", phone, ex.getMessage());
      return new DeliveryResult(false, "Could not send the SMS OTP.");
    }
  }

  private DeliveryResult sendEmail(String email, String otp) {
    String body = "Your Fairyland login OTP is " + otp + ". It expires in 5 minutes.";
    log.info("OTP email to {} : {}", email, otp);
    if (mailHost == null || mailHost.isBlank() || mailSender == null) {
      log.info("Email OTP not sent over SMTP (MAIL_HOST is empty).");
      return new DeliveryResult(false, "Email delivery is not configured on this server.");
    }
    try {
      SimpleMailMessage message = new SimpleMailMessage();
      String from = properties.getMail() == null ? null : properties.getMail().getFrom();
      message.setFrom(from == null || from.isBlank() ? "Fairyland <noreply@fairyland.local>" : from);
      message.setTo(email);
      message.setSubject("Your Fairyland login OTP");
      message.setText(body);
      mailSender.send(message);
      log.info("OTP email delivered to {}", email);
      return new DeliveryResult(true, null);
    } catch (Exception ex) {
      log.warn("Could not send OTP email to {}: {}", email, ex.getMessage());
      return new DeliveryResult(false, "Could not send the email OTP.");
    }
  }

  public record DeliveryResult(boolean delivered, String reason) {}
}
