package com.fairyland.common.storage;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3Configuration;
import software.amazon.awssdk.services.s3.model.CreateBucketRequest;
import software.amazon.awssdk.services.s3.model.DeleteObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.model.S3Exception;

public class ObjectStorage {
  private static final Logger log = LoggerFactory.getLogger(ObjectStorage.class);
  private final FairylandProperties properties;
  private final S3Client client;

  public ObjectStorage(FairylandProperties properties) {
    this.properties = properties;
    FairylandProperties.Minio minio = properties.getMinio();
    String region = blank(minio.getRegion()) ? "us-east-1" : minio.getRegion().trim();
    var builder = S3Client.builder()
        .region(Region.of(region))
        .credentialsProvider(StaticCredentialsProvider.create(
            AwsBasicCredentials.create(minio.getAccessKey(), minio.getSecretKey())))
        .serviceConfiguration(S3Configuration.builder()
            .pathStyleAccessEnabled(!amazon(minio) && minio.isPathStyle())
            .useArnRegionEnabled(true)
            .build());
    if (!amazon(minio)) {
      builder.endpointOverride(URI.create(minio.getEndpoint()));
    }
    this.client = builder.build();
  }

  public void ensureBucket() {
    if (amazon(properties.getMinio())) {
      confirmAmazon();
      return;
    }
    String bucket = sdkBucket();
    try {
      client.headBucket(HeadBucketRequest.builder().bucket(bucket).build());
    } catch (NoSuchBucketException ex) {
      client.createBucket(CreateBucketRequest.builder().bucket(bucket).build());
    } catch (S3Exception ex) {
      if (ex.statusCode() == 404) {
        client.createBucket(CreateBucketRequest.builder().bucket(bucket).build());
        return;
      }
      log.warn("Object storage is not reachable yet: {}", ex.getMessage());
    } catch (RuntimeException ex) {
      log.warn("Object storage is not reachable yet: {}", ex.getMessage());
    }
  }

  public String location(String key) {
    String objectKey = keyFor(key);
    return "s3://" + label() + "/" + objectKey;
  }

  public StoredObject putFolder(String key) {
    String folderKey = key.endsWith("/") ? key : key + "/";
    return put(folderKey, new ByteArrayInputStream(new byte[0]), 0, "application/x-directory");
  }

  public StoredObject put(String key, InputStream body, long size, String contentType) {
    String objectKey = keyFor(key);
    String bucket = sdkBucket();
    try {
      client.putObject(
          PutObjectRequest.builder()
              .bucket(bucket)
              .key(objectKey)
              .contentType(contentType)
              .build(),
          RequestBody.fromInputStream(body, size));
      return new StoredObject(label(), objectKey, "s3://" + label() + "/" + objectKey);
    } catch (RuntimeException ex) {
      log.warn("Could not store {}: {}", objectKey, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store the file");
    }
  }

  public InputStream get(String key) {
    try {
      return client.getObject(GetObjectRequest.builder()
          .bucket(sdkBucket())
          .key(keyFor(key))
          .build());
    } catch (RuntimeException ex) {
      log.warn("Could not read {}: {}", keyFor(key), ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not read the file");
    }
  }

  private void confirmAmazon() {
    String key = keyFor(".fairyland-connection");
    try {
      byte[] body = "fairyland".getBytes(StandardCharsets.UTF_8);
      client.putObject(
          PutObjectRequest.builder().bucket(sdkBucket()).key(key).contentType("text/plain").build(),
          RequestBody.fromBytes(body));
      client.getObject(GetObjectRequest.builder().bucket(sdkBucket()).key(key).build()).close();
      log.info("Amazon S3 is connected. Files are stored at s3://{}/{}", label(), prefixLabel());
      try {
        client.deleteObject(DeleteObjectRequest.builder().bucket(sdkBucket()).key(key).build());
      } catch (RuntimeException ignored) {
        log.info("Connection check file left at s3://{}/{}", label(), key);
      }
    } catch (Exception ex) {
      log.warn("Amazon S3 is not accepting files yet: {}", ex.getMessage());
    }
  }

  private String sdkBucket() {
    return properties.getMinio().getBucket();
  }

  private String label() {
    String label = properties.getMinio().getLabel();
    return blank(label) ? sdkBucket() : label.trim();
  }

  private String prefixLabel() {
    String prefix = properties.getMinio().getPrefix();
    return blank(prefix) ? "" : prefix.trim().replaceAll("^/+", "").replaceAll("/+$", "") + "/";
  }

  private String keyFor(String key) {
    String prefix = prefixLabel();
    if (prefix.isEmpty() || key.startsWith(prefix)) {
      return key;
    }
    return prefix + key;
  }

  private static boolean amazon(FairylandProperties.Minio minio) {
    return minio.getEndpoint() != null && minio.getEndpoint().trim().equalsIgnoreCase("aws");
  }

  private static boolean blank(String value) {
    return value == null || value.isBlank();
  }
}
