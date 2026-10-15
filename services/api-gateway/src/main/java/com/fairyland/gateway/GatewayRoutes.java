package com.fairyland.gateway;

import java.util.Map;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.MediaType;
import org.springframework.web.reactive.function.server.RouterFunction;
import org.springframework.web.reactive.function.server.RouterFunctions;
import org.springframework.web.reactive.function.server.ServerResponse;

@Configuration
public class GatewayRoutes {
  @Bean
  RouterFunction<ServerResponse> gatewayHealth() {
    return RouterFunctions.route()
        .GET("/health", request -> ServerResponse.ok().bodyValue(Map.of("status", "UP")))
        .GET("/", request -> ServerResponse.ok().contentType(MediaType.TEXT_HTML).bodyValue("""
            <!DOCTYPE html>
            <html><head><meta charset="utf-8"><title>Fairyland</title></head>
            <body style="font-family:sans-serif;max-width:40rem;margin:3rem auto">
            <h1>Fairyland API is running</h1>
            <p>This address is the API, not the coaching screens.</p>
            <p>Run the Flutter app, then on the login screen set Server to <code>http://localhost:9080</code> in Chrome, or <code>http://10.0.2.2:9080</code> in the Android emulator.</p>
            </body></html>
            """))
        .build();
  }
}
