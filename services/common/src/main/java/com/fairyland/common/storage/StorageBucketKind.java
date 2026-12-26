package com.fairyland.common.storage;

/** Target S3 bucket for uploads (separate buckets for large video vs documents/PDFs). */
public enum StorageBucketKind {
  VIDEO,
  DOCUMENT
}