package com.solapur.turf.common;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;

/**
 * Centralized business clock locked to the configured business timezone (Asia/Kolkata).
 */
@Component
public class TimeProvider {

    private final ZoneId zoneId;

    public TimeProvider(@Value("${app.timezone:Asia/Kolkata}") String timezone) {
        this.zoneId = ZoneId.of(timezone);
    }

    public ZoneId zoneId() {
        return zoneId;
    }

    public Clock clock() {
        return Clock.system(zoneId);
    }

    public LocalDate today() {
        return LocalDate.now(zoneId);
    }

    public LocalTime nowTime() {
        return LocalTime.now(zoneId);
    }

    public LocalDateTime nowDateTime() {
        return LocalDateTime.now(zoneId);
    }
}
