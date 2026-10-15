package com.fairyland.assessment;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.messaging.FairylandRabbitConfig;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;

@SpringBootApplication
@Import(FairylandRabbitConfig.class)
public class AssessmentApplication {
  public static void main(String[] args) {
    SpringApplication.run(AssessmentApplication.class, args);
  }

  @Bean
  AcademicClient academicClient(FairylandProperties properties) {
    return new AcademicClient(properties);
  }

  @Bean
  IdentityClient identityClient(FairylandProperties properties) {
    return new IdentityClient(properties);
  }
}
