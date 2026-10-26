package com.fairyland.common.storage;

public record StorageStatus(
    boolean connected,
    String bucket,
    String prefix,
    String backend,
    String message) {}
