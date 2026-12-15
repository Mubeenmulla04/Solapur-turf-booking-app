package com.solapur.turf.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Web MVC configuration. All uploaded files are served exclusively through FileController
 * so path traversal, extension checks, authorization, and security headers are always enforced.
 */
@Configuration
public class WebConfig implements WebMvcConfigurer {
}
