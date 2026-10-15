package com.fairyland.common;

public enum AccessState {
  ACTIVE,
  NOT_ENROLLED,
  NOT_STARTED,
  ENDED,
  NOT_ASSIGNED;

  public boolean enrolled() {
    return this == ACTIVE || this == NOT_STARTED || this == ENDED;
  }
}
