package com.fairyland.common;

import com.fairyland.common.security.JwtService;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
@EnableConfigurationProperties(FairylandProperties.class)
public class FairylandCommonConfig {
  @Bean
  public JwtService jwtService(FairylandProperties properties) {
    return new JwtService(properties);
  }
}
