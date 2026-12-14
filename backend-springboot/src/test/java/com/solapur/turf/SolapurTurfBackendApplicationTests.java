package com.solapur.turf;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

@SpringBootTest(properties = {
    "razorpay.key.id=rzp_test_ci_placeholder",
    "razorpay.key.secret=ci-placeholder-not-a-real-secret",
    "razorpay.webhook.secret=ci-webhook-placeholder"
})
@ActiveProfiles("test")
@TestPropertySource(locations = "classpath:application.properties")
class SolapurTurfBackendApplicationTests {

    @Test
    void contextLoads() {
        // Verifies the Spring context starts without errors
    }
}
