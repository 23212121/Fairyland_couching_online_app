package com.fairyland.academic;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.messaging.FairylandRabbitConfig;
import com.fairyland.common.storage.ObjectStorage;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.SpringApplication;
import com.fairyland.common.storage.StoredFile;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.autoconfigure.domain.EntityScan;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EntityScan(basePackageClasses = {AcademicApplication.class, StoredFile.class})
@Import(FairylandRabbitConfig.class)
@EnableScheduling
public class AcademicApplication {
  public static void main(String[] args) {
    SpringApplication.run(AcademicApplication.class, args);
  }

  @Bean
  IdentityClient identityClient(FairylandProperties properties) {
    return new IdentityClient(properties);
  }

  @Bean
  ObjectStorage objectStorage(FairylandProperties properties) {
    return new ObjectStorage(properties);
  }

  @Bean
  ApplicationRunner bucketReady(ObjectStorage storage) {
    return args -> storage.ensureBucket();
  }
}
