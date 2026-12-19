package com.solapur.turf;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;

@SpringBootTest
@ActiveProfiles("test")
class SolapurTurfBackendApplicationTests {

    @Test
    void contextLoads() {
        // Verifies the Spring context starts cleanly with test profile defaults
    }
}
