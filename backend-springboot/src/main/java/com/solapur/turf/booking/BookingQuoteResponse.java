package com.solapur.turf.booking;

import lombok.Builder;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;

@Data
@Builder
public class BookingQuoteResponse {
    private UUID turfId;
    private String turfName;
    private LocalDate bookingDate;
    private LocalTime startTime;
    private LocalTime endTime;
    private BigDecimal durationHours;
    private BigDecimal baseAmount;
    private BigDecimal dynamicSurcharge;
    private BigDecimal totalPayable;
    private String currency;
    private int reservationExpiryMinutes;
}
