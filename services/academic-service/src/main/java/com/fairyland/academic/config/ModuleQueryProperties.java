package com.fairyland.academic.config;

import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

@Component
public class ModuleQueryProperties {
  private final Environment env;

  public ModuleQueryProperties(Environment env) {
    this.env = env;
  }

  public String school(String key) {
    return env.getProperty("school.query." + key, "");
  }

  public String coaching(String key) {
    return env.getProperty("coaching.query." + key, "");
  }
}
