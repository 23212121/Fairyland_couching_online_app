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
  private Upi upi = new Upi();
  private Mail mail = new Mail();
  private Sms sms = new Sms();
  private Seed seed = new Seed();
  private School school = new School();
  private VideoUpload videoUpload = new VideoUpload();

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
    /** Video / multipart lesson uploads (defaults to {@link #bucket} when blank). */
    private String videoBucket = "";
    /** PDFs, assignment papers, images, and other documents (defaults to {@link #bucket} when blank). */
    private String documentBucket = "";
    /** Shown in stored paths. The SDK still calls the bucket field, which may be an access point alias. */
    private String label = "";
    private String region = "us-east-1";
    private boolean pathStyle = true;
    /** Object key prefix required by the bucket policy, for example patient-documents. */
    private String prefix = "";
    /**
     * Host browsers use for presigned PUT (e.g. http://localhost:9000). SDK uploads from Docker still use
     * {@link #endpoint}.
     */
    private String publicEndpoint = "";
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
  public static class Upi {
    private String vpa = "fairyland@upi";
    private String merchantName = "Fairyland Education";
    private String instructions = "Pay the exact amount in any UPI app, keep the 12-digit UTR, then submit it here. Opening a UPI app or uploading a screenshot does not activate the course.";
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

  /** Geofence + Wi-Fi rules for teacher clock-in (server validates; do not trust the app alone). */
  @Getter
  @Setter
  public static class School {
    private String name = "ABC Coaching Institute";
    private double latitude = 28.5355;
    private double longitude = 77.3910;
    private int radiusMeters = 100;
    private boolean wifiVerificationRequired = true;
    /** Comma-separated SSID hints; matched case-insensitively when the client reports Wi-Fi. */
    private String allowedWifiSsids = "Fairyland-School,FairylandStaff";
    /** When false, admins may clock in without geofence (teachers always validated). */
    private boolean strictGeofence = true;
    /**
     * Comma-separated public IPs for campus internet (web clock-in). Browsers cannot read Wi-Fi SSID; requests
     * from these IPs can pass Wi-Fi handshake without SSID.
     */
    private String allowedPublicIps = "127.0.0.1,::1,0:0:0:0:0:0:0:1";
  }

  @Getter
  @Setter
  public static class VideoUpload {
    /** Maximum object size (5 GiB default). */
    private long maxBytes = 5L * 1024 * 1024 * 1024;
    /** Multipart part size (32 MiB). */
    private long partSizeBytes = 128L * 1024 * 1024;
    private int parallelParts = 6;
    private int retryAttempts = 3;
    /** Presigned URL lifetime for each part upload. */
    private int presignMinutes = 60;
    /** Legacy single-request uploads below this size may still use /api/menus/.../files. */
    private long directUploadMaxBytes = 512L * 1024 * 1024;
    private String allowedExtensions = "mp4,mov,mkv,avi,webm,m4v";
  }

  public boolean razorpayConfigured() {
    return razorpay != null
        && razorpay.getKeyId() != null
        && razorpay.getKeyId().startsWith("rzp_")
        && razorpay.getKeySecret() != null
        && !razorpay.getKeySecret().isBlank();
  }
}
