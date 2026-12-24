package com.fairyland.identity.service;

import com.fairyland.common.FairylandProperties;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class OtpDeliveryService {
  private static final Logger log = LoggerFactory.getLogger(OtpDeliveryService.class);
  private final FairylandProperties properties;
  private final boolean echoOtp;
  private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(8)).build();

  public OtpDeliveryService(
      FairylandProperties properties,
      @Value("${fairyland.otp.dev-echo:true}") boolean echoOtp) {
    this.properties = properties;
    this.echoOtp = echoOtp;
  }

  public boolean echoOtp() {
    return echoOtp;
  }

  public void send(String channel, String destination, String otp) {
    if ("PHONE".equals(channel)) {
      sendSms(destination, otp);
    } else {
      sendEmail(destination, otp);
    }
  }

  private void sendSms(String phone, String otp) {
    String url = properties.getSms() == null ? null : properties.getSms().getUrl();
    String body = "Your Fairyland login OTP is " + otp + ". It expires in 5 minutes.";
    if (url == null || url.isBlank()) {
      log.info("OTP SMS to {} : {}", phone, otp);
      return;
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
      http.send(request, HttpResponse.BodyHandlers.discarding());
    } catch (Exception ex) {
      log.warn("Could not send OTP SMS to {}: {}", phone, ex.getMessage());
      log.info("OTP SMS to {} : {}", phone, otp);
    }
  }

  private void sendEmail(String email, String otp) {
    log.info("OTP email to {} : {}", email, otp);
  }
}
