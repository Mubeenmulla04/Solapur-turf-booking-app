package com.solapur.turf.turf;

import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.ResourceNotFoundException;
import com.solapur.turf.common.TimeProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SlotService {

    private final BookingRepository bookingRepository;
    private final TurfListingRepository turfListingRepository;
    private final AvailabilitySlotRepository availabilitySlotRepository;
    private final DynamicPricingRuleRepository dynamicPricingRuleRepository;
    private final TimeProvider timeProvider;

    @Transactional(readOnly = true)
    public List<AvailabilitySlotDto> getAvailableSlots(UUID turfId, LocalDate date) {
        return generateSlots(turfId, date, true).stream()
                .filter(slot -> slot.getStatus() == SlotStatus.AVAILABLE)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<AvailabilitySlotDto> getAllSlots(UUID turfId, LocalDate date) {
        return generateSlots(turfId, date, false);
    }

    private List<AvailabilitySlotDto> generateSlots(UUID turfId, LocalDate date, boolean requirePubliclyBookable) {
        LocalDateTime nowDt = timeProvider.nowDateTime();
        LocalDate today = nowDt.toLocalDate();
        LocalTime nowTime = nowDt.toLocalTime();
        boolean isToday = date.equals(today);
        boolean isPastDate = date.isBefore(today);

        TurfListing turf = turfListingRepository.findById(turfId)
                .orElseThrow(() -> new ResourceNotFoundException("Turf", "id", turfId));

        if (requirePubliclyBookable && (!turf.isActive() || !turf.isVerified()
                || !TurfService.isOwnerSubscriptionValid(turf.getOwner(), nowDt))) {
            throw new ApiException("Turf is not available for booking", HttpStatus.NOT_FOUND);
        }

        List<Booking> existingBookings = bookingRepository.findActiveByTurfIdAndDate(turfId, date)
                .stream()
                .filter(b -> !b.isReservationExpired(nowDt))
                .toList();

        List<AvailabilitySlot> explicitSlots = availabilitySlotRepository.findByTurfIdAndDate(turfId, date);

        List<DynamicPricingRule> rules = dynamicPricingRuleRepository.findByTurfIdAndIsActiveTrue(turfId);

        LocalTime opening = turf.getOpeningTime() != null ? turf.getOpeningTime() : LocalTime.of(6, 0);
        LocalTime closing = turf.getClosingTime() != null ? turf.getClosingTime() : LocalTime.of(23, 0);

        List<AvailabilitySlotDto> dailySlots = new ArrayList<>();
        if (!opening.isBefore(closing)) {
            return dailySlots;
        }
        LocalTime currentSlotTime = opening;

        while (currentSlotTime.isBefore(closing)) {
            LocalTime slotEnd = currentSlotTime.plusHours(1);
            if (slotEnd.isAfter(closing)) break;

            final LocalTime checkStart = currentSlotTime;
            final LocalTime checkEnd = slotEnd;

            boolean isBooked = existingBookings.stream().anyMatch(b ->
                    checkStart.isBefore(b.getEndTime()) && checkEnd.isAfter(b.getStartTime()));

            AvailabilitySlot explicitSlot = explicitSlots.stream()
                    .filter(s -> s.getStartTime().equals(checkStart))
                    .findFirst()
                    .orElse(null);

            SlotStatus status;
            if (isBooked) {
                status = SlotStatus.BOOKED;
            } else if (explicitSlot != null && explicitSlot.getStatus() != SlotStatus.AVAILABLE) {
                status = explicitSlot.getStatus();
            } else if (isPastDate || (isToday && !checkStart.isAfter(nowTime))) {
                status = SlotStatus.BOOKED;
            } else {
                status = SlotStatus.AVAILABLE;
            }

            BigDecimal slotPrice = (explicitSlot != null && explicitSlot.getPrice() != null
                    && explicitSlot.getPrice().compareTo(BigDecimal.ZERO) > 0)
                    ? explicitSlot.getPrice()
                    : computeHourlySlotPrice(turf, date, checkStart, checkEnd, rules);

            dailySlots.add(AvailabilitySlotDto.builder()
                    .id(explicitSlot != null ? explicitSlot.getId() : UUID.randomUUID())
                    .turfId(turfId)
                    .date(date)
                    .startTime(checkStart)
                    .endTime(checkEnd)
                    .status(status)
                    .price(slotPrice)
                    .build());

            currentSlotTime = slotEnd;
        }

        return dailySlots;
    }

    public static BigDecimal computeHourlySlotPrice(
            TurfListing turf,
            LocalDate date,
            LocalTime slotStart,
            LocalTime slotEnd,
            List<DynamicPricingRule> rules) {
        int dayOfWeek = date.getDayOfWeek().getValue();
        BigDecimal multiplier = BigDecimal.ONE;

        for (DynamicPricingRule rule : rules) {
            if ((rule.getDayOfWeek() == null || rule.getDayOfWeek() == dayOfWeek)
                    && rule.getStartTime().isBefore(slotEnd)
                    && slotStart.isBefore(rule.getEndTime())) {
                if (rule.getMultiplier().compareTo(multiplier) > 0) {
                    multiplier = rule.getMultiplier();
                }
            }
        }

        BigDecimal baseRate = turf.getHourlyRate();
        if (multiplier.compareTo(BigDecimal.ONE) == 0 && turf.getPeakHourRate() != null
                && turf.getPeakHourRate().compareTo(baseRate) > 0 && isInPeakHours(turf.getPeakHours(), slotStart, slotEnd)) {
            baseRate = turf.getPeakHourRate();
        }

        long minutes = java.time.Duration.between(slotStart, slotEnd).toMinutes();
        BigDecimal hours = BigDecimal.valueOf(minutes).divide(BigDecimal.valueOf(60), 4, RoundingMode.HALF_UP);
        return baseRate.multiply(multiplier).multiply(hours).setScale(2, RoundingMode.HALF_UP);
    }

    private static boolean isInPeakHours(List<String> peakHours, LocalTime slotStart, LocalTime slotEnd) {
        if (peakHours == null || peakHours.isEmpty()) return false;
        for (String window : peakHours) {
            if (window == null || !window.contains("-")) continue;
            String[] parts = window.split("-");
            if (parts.length != 2) continue;
            try {
                LocalTime pStart = LocalTime.parse(parts[0].trim());
                LocalTime pEnd = LocalTime.parse(parts[1].trim());
                if (pStart.isBefore(slotEnd) && slotStart.isBefore(pEnd)) {
                    return true;
                }
            } catch (Exception ignored) {
            }
        }
        return false;
    }
}
