package com.fairyland.common.storage;

import com.fairyland.common.FairylandProperties;

/**
 * Common entry point: one shared S3 connection, separate {@link ObjectStorage} instances per bucket kind.
 */
public final class FairylandObjectStorage {
  private final ObjectStorage video;
  private final ObjectStorage documents;

  public FairylandObjectStorage(FairylandProperties properties) {
    this(new S3ConnectionFactory(properties), properties);
  }

  public FairylandObjectStorage(S3ConnectionFactory connection, FairylandProperties properties) {
    this.video = new ObjectStorage(connection, properties, StorageBucketKind.VIDEO);
    this.documents = new ObjectStorage(connection, properties, StorageBucketKind.DOCUMENT);
  }

  public ObjectStorage video() {
    return video;
  }

  public ObjectStorage documents() {
    return documents;
  }

  /** Route uploads by catalog kind (VIDEO vs PDF/image/document). */
  public ObjectStorage forMediaKind(String kind) {
    if (kind != null && "VIDEO".equalsIgnoreCase(kind.trim())) {
      return video;
    }
    return documents;
  }

  public void ensureBuckets() {
    video.ensureBucket();
    documents.ensureBucket();
  }
}