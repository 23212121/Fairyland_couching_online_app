package com.fairyland.common.storage;

import com.fairyland.common.FairylandProperties;
import java.net.URI;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3Configuration;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;

/**
 * Creates and shares one S3 client (credentials + endpoint) for all buckets in this deployment.
 */
public final class S3ConnectionFactory {
  private final FairylandProperties properties;
  private final S3Client client;

  public S3ConnectionFactory(FairylandProperties properties) {
    this.properties = properties;
    this.client = buildClient(properties.getMinio());
  }

  public S3Client client() {
    return client;
  }

  public FairylandProperties properties() {
    return properties;
  }

  public S3Presigner newPresigner() {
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
      builder.endpointOverride(URI.create(presignEndpoint(minio)));
    }
    return builder.build();
  }

  private static S3Client buildClient(FairylandProperties.Minio minio) {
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
    return builder.build();
  }

  private static String presignEndpoint(FairylandProperties.Minio minio) {
    if (!blank(minio.getPublicEndpoint())) {
      return minio.getPublicEndpoint().trim();
    }
    return minio.getEndpoint();
  }

  static boolean amazon(FairylandProperties.Minio minio) {
    return minio.getEndpoint() != null && minio.getEndpoint().trim().equalsIgnoreCase("aws");
  }

  static boolean blank(String value) {
    return value == null || value.isBlank();
  }

  static String resolveBucket(FairylandProperties.Minio minio, StorageBucketKind kind) {
    return switch (kind) {
      case VIDEO -> blank(minio.getVideoBucket()) ? minio.getBucket() : minio.getVideoBucket().trim();
      case DOCUMENT -> blank(minio.getDocumentBucket()) ? minio.getBucket() : minio.getDocumentBucket().trim();
    };
  }
}