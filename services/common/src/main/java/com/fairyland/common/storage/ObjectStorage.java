package com.fairyland.common.storage;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.api.ApiException;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3Configuration;
import software.amazon.awssdk.services.s3.model.AbortMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CompleteMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CompletedMultipartUpload;
import software.amazon.awssdk.services.s3.model.CompletedPart;
import software.amazon.awssdk.services.s3.model.CreateBucketRequest;
import software.amazon.awssdk.services.s3.model.CreateMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CreateMultipartUploadResponse;
import software.amazon.awssdk.services.s3.model.DeleteObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectRequest;
import software.amazon.awssdk.services.s3.model.ListPartsRequest;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.Part;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.model.S3Exception;
import software.amazon.awssdk.services.s3.model.UploadPartRequest;
import software.amazon.awssdk.services.s3.model.UploadPartResponse;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;
import software.amazon.awssdk.services.s3.presigner.model.GetObjectPresignRequest;
import software.amazon.awssdk.services.s3.presigner.model.PresignedGetObjectRequest;
import software.amazon.awssdk.services.s3.presigner.model.PresignedUploadPartRequest;
import software.amazon.awssdk.services.s3.presigner.model.UploadPartPresignRequest;

public class ObjectStorage {
  private static final Logger log = LoggerFactory.getLogger(ObjectStorage.class);

  public record MultipartUploadRef(String uploadId, String bucket, String objectKey) {}

  public record ListedPart(int partNumber, String etag, long sizeBytes) {}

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

  public StorageStatus status() {
    FairylandProperties.Minio minio = properties.getMinio();
    String backend = amazon(minio) ? "amazon-s3" : "s3-compatible";
    String bucketLabel = label();
    String prefix = prefixLabel();
    try {
      client.headBucket(HeadBucketRequest.builder().bucket(sdkBucket()).build());
    } catch (RuntimeException ex) {
      return new StorageStatus(false, bucketLabel, prefix, backend, "Bucket is not reachable");
    }
    try {
      uploadCheck();
      return new StorageStatus(
          true,
          bucketLabel,
          prefix,
          backend,
          amazon(minio) ? "Amazon S3 accepts uploads" : "Object storage accepts uploads");
    } catch (RuntimeException ex) {
      return new StorageStatus(false, bucketLabel, prefix, backend, "Upload check failed");
    }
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

  public InputStream getRange(String key, long start, long endInclusive) {
    try {
      return client.getObject(GetObjectRequest.builder()
          .bucket(sdkBucket())
          .key(keyFor(key))
          .range("bytes=" + start + "-" + endInclusive)
          .build());
    } catch (RuntimeException ex) {
      log.warn("Could not read {} (range {}-{}): {}", keyFor(key), start, endInclusive, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not read the file");
    }
  }

  public MultipartUploadRef beginMultipartUpload(String key, String contentType) {
    String objectKey = keyFor(key);
    String bucket = sdkBucket();
    try {
      CreateMultipartUploadResponse created = client.createMultipartUpload(
          CreateMultipartUploadRequest.builder()
              .bucket(bucket)
              .key(objectKey)
              .contentType(contentType == null || contentType.isBlank() ? "application/octet-stream" : contentType)
              .build());
      return new MultipartUploadRef(created.uploadId(), bucket, objectKey);
    } catch (RuntimeException ex) {
      log.warn("Could not begin multipart upload for {}: {}", objectKey, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not start the multipart upload");
    }
  }

  public String uploadPart(String objectKey, String uploadId, int partNumber, InputStream body, long contentLength) {
    String key = keyFor(objectKey);
    try {
      UploadPartResponse response = client.uploadPart(
          UploadPartRequest.builder()
              .bucket(sdkBucket())
              .key(key)
              .uploadId(uploadId)
              .partNumber(partNumber)
              .contentLength(contentLength)
              .build(),
          RequestBody.fromInputStream(body, contentLength));
      return trimEtag(response.eTag());
    } catch (RuntimeException ex) {
      log.warn("Could not upload part {} for {}: {}", partNumber, key, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not store upload chunk");
    }
  }

  public String presignUploadPart(String objectKey, String uploadId, int partNumber, Duration expiry) {
    try (S3Presigner presigner = presigner()) {
      UploadPartRequest part = UploadPartRequest.builder()
          .bucket(sdkBucket())
          .key(keyFor(objectKey))
          .uploadId(uploadId)
          .partNumber(partNumber)
          .build();
      PresignedUploadPartRequest signed = presigner.presignUploadPart(
          UploadPartPresignRequest.builder().signatureDuration(expiry).uploadPartRequest(part).build());
      return signed.url().toExternalForm();
    } catch (RuntimeException ex) {
      log.warn("Could not presign part {} for {}: {}", partNumber, objectKey, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not prepare upload URL for this chunk");
    }
  }

  public List<ListedPart> listUploadedParts(String objectKey, String uploadId) {
    String key = keyFor(objectKey);
    String bucket = sdkBucket();
    List<ListedPart> parts = new ArrayList<>();
    Integer token = null;
    try {
      do {
        var response = client.listParts(ListPartsRequest.builder()
            .bucket(bucket)
            .key(key)
            .uploadId(uploadId)
            .partNumberMarker(token)
            .build());
        for (Part part : response.parts()) {
          parts.add(new ListedPart(part.partNumber(), trimEtag(part.eTag()), part.size()));
        }
        token = response.isTruncated() ? response.nextPartNumberMarker() : null;
      } while (token != null);
    } catch (RuntimeException ex) {
      log.warn("Could not list parts for {}: {}", key, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not read uploaded parts from storage");
    }
    parts.sort(Comparator.comparingInt(ListedPart::partNumber));
    return parts;
  }

  public StoredObject completeMultipartUpload(String objectKey, String uploadId, List<ListedPart> parts) {
    if (parts == null || parts.isEmpty()) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "No uploaded parts were found");
    }
    String key = keyFor(objectKey);
    String bucket = sdkBucket();
  List<CompletedPart> completed = new ArrayList<>();
    for (ListedPart part : parts) {
      String etag = part.etag() == null ? "" : part.etag();
      if (!etag.startsWith("\"")) {
        etag = "\"" + etag + "\"";
      }
      completed.add(CompletedPart.builder().partNumber(part.partNumber()).eTag(etag).build());
    }
    try {
      client.completeMultipartUpload(CompleteMultipartUploadRequest.builder()
          .bucket(bucket)
          .key(key)
          .uploadId(uploadId)
          .multipartUpload(CompletedMultipartUpload.builder().parts(completed).build())
          .build());
      client.headObject(HeadObjectRequest.builder().bucket(bucket).key(key).build());
      return new StoredObject(label(), key, "s3://" + label() + "/" + key);
    } catch (RuntimeException ex) {
      log.warn("Could not complete multipart upload for {}: {}", key, ex.getMessage());
      throw new ApiException(HttpStatus.BAD_GATEWAY, "Could not finish the multipart upload");
    }
  }

  public void abortMultipartUpload(String objectKey, String uploadId) {
    String key = keyFor(objectKey);
    try {
      client.abortMultipartUpload(AbortMultipartUploadRequest.builder()
          .bucket(sdkBucket())
          .key(key)
          .uploadId(uploadId)
          .build());
    } catch (RuntimeException ex) {
      log.warn("Could not abort multipart upload for {}: {}", key, ex.getMessage());
    }
  }

  public Optional<String> presignedGetUrl(String key, Duration expiry) {
    String objectKey = keyFor(key);
    try (S3Presigner presigner = presigner()) {
      GetObjectRequest get = GetObjectRequest.builder().bucket(sdkBucket()).key(objectKey).build();
      PresignedGetObjectRequest signed = presigner.presignGetObject(
          GetObjectPresignRequest.builder().signatureDuration(expiry).getObjectRequest(get).build());
      return Optional.of(signed.url().toExternalForm());
    } catch (RuntimeException ex) {
      log.warn("Could not presign {}: {}", objectKey, ex.getMessage());
      return Optional.empty();
    }
  }

  private S3Presigner presigner() {
    FairylandProperties.Minio minio = properties.getMinio();
    String region = blank(minio.getRegion()) ? "us-east-1" : minio.getRegion().trim();
    var builder = S3Presigner.builder()
        .region(Region.of(region))
        .credentialsProvider(StaticCredentialsProvider.create(
            AwsBasicCredentials.create(minio.getAccessKey(), minio.getSecretKey())))
        .serviceConfiguration(S3Configuration.builder()
            .pathStyleAccessEnabled(!amazon(minio) && minio.isPathStyle())
            .useArnRegionEnabled(true)
            .build());
    if (!amazon(minio)) {
      builder.endpointOverride(URI.create(presignEndpoint()));
    }
    return builder.build();
  }

  private String presignEndpoint() {
    FairylandProperties.Minio minio = properties.getMinio();
    if (!blank(minio.getPublicEndpoint())) {
      return minio.getPublicEndpoint().trim();
    }
    return minio.getEndpoint();
  }

  private void confirmAmazon() {
    try {
      uploadCheck();
      log.info("Amazon S3 is connected. Files are stored at s3://{}/{}", label(), prefixLabel());
    } catch (Exception ex) {
      log.warn("Amazon S3 is not accepting files yet: {}", ex.getMessage());
    }
  }

  private void uploadCheck() {
    String key = keyFor(".fairyland-connection");
    byte[] body = "fairyland".getBytes(StandardCharsets.UTF_8);
    client.putObject(
        PutObjectRequest.builder().bucket(sdkBucket()).key(key).contentType("text/plain").build(),
        RequestBody.fromBytes(body));
    try (InputStream ignored = client.getObject(GetObjectRequest.builder().bucket(sdkBucket()).key(key).build())) {
      // read check only
    } catch (IOException ex) {
      throw new RuntimeException(ex);
    }
    try {
      client.deleteObject(DeleteObjectRequest.builder().bucket(sdkBucket()).key(key).build());
    } catch (RuntimeException ignored) {
      log.info("Connection check file left at s3://{}/{}", label(), key);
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

  private static String trimEtag(String etag) {
    if (etag == null) {
      return "";
    }
    String value = etag.trim();
    if (value.startsWith("\"") && value.endsWith("\"") && value.length() >= 2) {
      return value.substring(1, value.length() - 1);
    }
    return value;
  }
}
