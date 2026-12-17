package com.solapur.turf.turf;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AvailabilitySlotService {

    private final AvailabilitySlotRepository slotRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final TurfListingRepository turfListingRepository;
    private final BookingRepository bookingRepository;
    private final TimeProvider timeProvider;

    /**
     * Toggles the status of a slot between AVAILABLE and BLOCKED.
     * Owners use this to manually reserve slots for phone bookings or maintenance.
     */
    @Transactional
    public AvailabilitySlotDto toggleSlotBlock(UUID userId, UUID turfId, LocalDate date, LocalTime startTime, LocalTime endTime) {
        if (startTime == null || endTime == null || !startTime.isBefore(endTime)) {
            throw new ApiException("Start time must be before end time", HttpStatus.BAD_REQUEST);
        }

        TurfListing turf = turfListingRepository.findById(turfId)
                .orElseThrow(() -> new ApiException("Turf not found", HttpStatus.NOT_FOUND));

        // Security: Verify ownership
        verifyOwnership(userId, turf);

        LocalDateTime now = timeProvider.nowDateTime();
        List<Booking> activeBookings = bookingRepository.findActiveByTurfIdAndDate(turfId, date);
        boolean overlapsBooking = activeBookings.stream()
                .filter(b -> !b.isReservationExpired(now))
                .anyMatch(b -> startTime.isBefore(b.getEndTime()) && endTime.isAfter(b.getStartTime()));
        if (overlapsBooking) {
            throw new ApiException(
                    "Cannot block or modify a slot that overlaps an active booking",
                    HttpStatus.CONFLICT);
        }

        Optional<AvailabilitySlot> existingSlotOpt = slotRepository.findByTurfIdAndDate(turfId, date).stream()
                .filter(s -> s.getStartTime().equals(startTime))
                .findFirst();

        AvailabilitySlot slot;
        if (existingSlotOpt.isPresent()) {
            slot = existingSlotOpt.get();
            if (slot.getStatus() == SlotStatus.BOOKED) {
                throw new ApiException("Cannot block/unblock a slot that is already booked.", HttpStatus.CONFLICT);
            }
            if (slot.getStatus() == SlotStatus.BLOCKED || slot.getStatus() == SlotStatus.MAINTENANCE) {
                slot.setStatus(SlotStatus.AVAILABLE);
            } else {
                slot.setStatus(SlotStatus.BLOCKED);
            }
        } else {
            // Slot doesn't exist yet, which means it was dynamically available. Block it.
            slot = AvailabilitySlot.builder()
                    .turf(turf)
                    .date(date)
                    .startTime(startTime)
                    .endTime(endTime)
                    .status(SlotStatus.BLOCKED)
                    .build();
        }

        AvailabilitySlot saved = slotRepository.save(slot);
        return AvailabilitySlotDto.builder()
                .id(saved.getId())
                .turfId(turf.getId())
                .date(saved.getDate())
                .startTime(saved.getStartTime())
                .endTime(saved.getEndTime())
                .status(saved.getStatus())
                .price(saved.getPrice())
                .turfName(turf.getName())
                .turfAddress(turf.getAddress())
                .build();
    }

    private void verifyOwnership(UUID userId, TurfListing turf) {
        TurfOwner owner = turfOwnerRepository.findByUserId(userId)
                .orElseThrow(() -> new ApiException("Owner profile not found", HttpStatus.NOT_FOUND));
        
        if (!turf.getOwner().getId().equals(owner.getId())) {
            throw new ApiException("You do not have permission to manage this turf's slots.", HttpStatus.FORBIDDEN);
        }
    }
}
