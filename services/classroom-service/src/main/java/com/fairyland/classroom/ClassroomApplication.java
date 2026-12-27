package com.fairyland.classroom;

import com.fairyland.common.FairylandProperties;
import com.fairyland.common.client.ServiceClients.AcademicClient;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.messaging.FairylandRabbitConfig;
import com.fairyland.common.storage.FairylandObjectStorage;
import com.fairyland.common.storage.ObjectStorage;
import com.fairyland.common.storage.S3ConnectionFactory;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.SpringApplication;
import com.fairyland.common.storage.StoredFile;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.autoconfigure.domain.EntityScan;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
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
  IdentityClient identityClient(FairylandProperties properties) {
    return new IdentityClient(properties);
  }

  @Bean
  S3ConnectionFactory s3ConnectionFactory(FairylandProperties properties) {
    return new S3ConnectionFactory(properties);
  }

  @Bean
  FairylandObjectStorage fairylandObjectStorage(S3ConnectionFactory connection, FairylandProperties properties) {
    return new FairylandObjectStorage(connection, properties);
  }

  @Bean
  @Primary
  ObjectStorage objectStorage(FairylandObjectStorage storage) {
    return storage.video();
  }

  @Bean
  ObjectStorage documentObjectStorage(FairylandObjectStorage storage) {
    return storage.documents();
  }

  @Bean
  ApplicationRunner bucketReady(FairylandObjectStorage storage) {
    return args -> storage.ensureBuckets();
  }
}
