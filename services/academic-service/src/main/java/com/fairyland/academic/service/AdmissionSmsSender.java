package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.AdmissionSms;
import com.fairyland.academic.repo.AdmissionSmsRepository;
import com.fairyland.common.FairylandProperties;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

@Service
public class AdmissionSmsSender {
  private static final Logger log = LoggerFactory.getLogger(AdmissionSmsSender.class);
  private final AdmissionSmsRepository messages;
  private final FairylandProperties properties;
  private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(8)).build();

  @Autowired
  public AdmissionSmsSender(AdmissionSmsRepository messages, FairylandProperties properties) {
    this.messages = messages;
    this.properties = properties;
  }

  public AdmissionSms send(UUID studentId, String studentName, String phone, String className) {
    String from = properties.getSms().getFrom();
    if (from == null || from.isBlank()) {
      from = "FAIRYLAND";
    }
    String to = digits(phone);
    String body = studentName + " is confirmed admitted in " + className + ".";
    AdmissionSms sms = new AdmissionSms();
    sms.setStudentId(studentId);
    sms.setFromNumber(from.trim());
    sms.setToNumber(to);
    sms.setBody(body.length() > 500 ? body.substring(0, 500) : body);
    sms.setStatus(deliver(sms.getFromNumber(), to, sms.getBody()));
    return messages.save(sms);
  }

  public AdmissionSms latest(UUID studentId) {
    return messages.findFirstByStudentIdOrderByCreatedAtDesc(studentId).orElse(null);
  }

  private String deliver(String from, String to, String body) {
    String url = properties.getSms().getUrl();
    if (url == null || url.isBlank()) {
      log.info("Admission SMS recorded. From {} to {} | {}", from, to, body);
      return "QUEUED";
    }
    String token = properties.getSms().getToken() == null ? "" : properties.getSms().getToken();
    String payload = "{\"from\":\"" + json(from) + "\",\"to\":\"" + json(to) + "\",\"message\":\"" + json(body) + "\"}";
    try {
      HttpRequest.Builder request = HttpRequest.newBuilder(URI.create(url.trim()))
          .timeout(Duration.ofSeconds(12))
          .header("Content-Type", "application/json")
          .POST(HttpRequest.BodyPublishers.ofString(payload, StandardCharsets.UTF_8));
      if (!token.isBlank()) {
        request.header("Authorization", "Bearer " + token.trim());
      }
      HttpResponse<String> response = http.send(request.build(), HttpResponse.BodyHandlers.ofString());
      if (response.statusCode() >= 200 && response.statusCode() < 300) {
        return "SENT";
      }
      log.warn("Admission SMS gateway returned {}", response.statusCode());
      return "FAILED";
    } catch (Exception ex) {
      log.warn("Admission SMS gateway could not be reached");
      return "FAILED";
    }
  }

  private String digits(String phone) {
    String cleaned = phone == null ? "" : phone.replaceAll("[^0-9]", "");
    if (cleaned.length() == 10) {
      return "91" + cleaned;
    }
    return cleaned;
  }

  private String json(String value) {
    return value.replace("\\", "\\\\").replace("\"", "\\\"");
  }
}
