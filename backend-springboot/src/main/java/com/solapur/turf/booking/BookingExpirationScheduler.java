package com.solapur.turf.booking;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@Slf4j
public class BookingExpirationScheduler {

    private final BookingService bookingService;

    @Scheduled(fixedDelayString = "${booking.reservation.sweep-interval-ms:30000}")
    public void sweepExpiredReservations() {
        try {
            int expired = bookingService.releaseExpiredReservations();
            if (expired > 0) {
                log.info("Released {} expired unpaid slot reservations", expired);
            }
        } catch (Exception e) {
            log.error("Error releasing expired reservations: {}", e.getMessage());
        }
    }
}
