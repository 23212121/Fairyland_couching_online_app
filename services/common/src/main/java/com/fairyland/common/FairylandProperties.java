package com.fairyland.common;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;

@Getter
@Setter
@ConfigurationProperties(prefix = "fairyland")
public class FairylandProperties {
  private String internalToken = "dev-internal-token";
  private String academicUrl = "http://localhost:8082";
  private String identityUrl = "http://localhost:8081";
  private String livekitApiKey = "devkey";
  private String livekitApiSecret = "devsecret-devsecret-devsecret-devsecret";
  private String livekitPublicUrl = "ws://10.0.2.2:7880";
  private Jwt jwt = new Jwt();
  private Minio minio = new Minio();
  private Razorpay razorpay = new Razorpay();
  private Mail mail = new Mail();
  private Sms sms = new Sms();
  private Seed seed = new Seed();

  @Getter
  @Setter
  public static class Jwt {
    private String secret = "dev-jwt-secret-key-must-be-32-bytes-min!!";
    private long accessMinutes = 60;
    private long refreshDays = 14;
  }

  @Getter
  @Setter
  public static class Minio {
    private String endpoint = "http://localhost:9000";
    private String accessKey = "fairyland";
    private String secretKey = "fairyland-secret";
    private String bucket = "fairyland";
    /** Shown in stored paths. The SDK still calls the bucket field, which may be an access point alias. */
    private String label = "";
    private String region = "us-east-1";
    private boolean pathStyle = true;
    /** Object key prefix required by the bucket policy, for example patient-documents. */
    private String prefix = "";
  }

  @Getter
  @Setter
  public static class Razorpay {
    private String keyId = "";
    private String keySecret = "";
    private String webhookSecret = "";
  }

  @Getter
  @Setter
  public static class Mail {
    private String from = "Fairyland Coaching <noreply@fairyland.local>";
  }

  @Getter
  @Setter
  public static class Sms {
    private String from = "FAIRYLAND";
    private String url = "";
    private String token = "";
  }

  @Getter
  @Setter
  public static class Seed {
    private String email = "admin@fairyland.local";
    private String password = "Admin@12345";
    private String name = "Fairyland Super Admin";
  }

  public boolean razorpayConfigured() {
    return razorpay != null
        && razorpay.getKeyId() != null
        && razorpay.getKeyId().startsWith("rzp_")
        && razorpay.getKeySecret() != null
        && !razorpay.getKeySecret().isBlank();
  }
}
