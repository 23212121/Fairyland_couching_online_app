package com.fairyland.common.ids;

import jakarta.persistence.EntityManager;
import java.time.Year;

public final class PublicIdGenerator {
  private PublicIdGenerator() {}

  public static String next(EntityManager entityManager, String sequenceName, String prefix) {
    Number value =
        (Number) entityManager.createNativeQuery("select nextval('" + sequenceName + "')").getSingleResult();
    return prefix + Year.now().getValue() + "-" + String.format("%04d", value.longValue());
  }
}
