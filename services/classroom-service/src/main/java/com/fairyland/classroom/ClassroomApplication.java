package com.fairyland.classroom;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.client.ServiceClients.AcademicClient;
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
@EntityScan(basePackageClasses = {ClassroomApplication.class, StoredFile.class})
@EnableScheduling
@Import(FairylandRabbitConfig.class)
public class ClassroomApplication {
  public static void main(String[] args) {
    SpringApplication.run(ClassroomApplication.class, args);
  }

  @Bean
  AcademicClient academicClient(FairylandProperties properties) {
    return new AcademicClient(properties);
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
