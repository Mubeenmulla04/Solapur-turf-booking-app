package com.solapur.turf.commission;

import com.solapur.turf.admin.AuditLogService;
import com.solapur.turf.admin.PlatformSettings;
import com.solapur.turf.admin.PlatformSettingsRepository;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.common.InvalidRequestException;
import com.solapur.turf.common.ResourceNotFoundException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * Authoritative financial service for platform commission resolution and calculation.
 *
 * <p>Commission calculation base: {@code booking.finalAmount}
 * ({@code (baseAmount + peakSurcharge) - discountAmount} in INR). All calculations strictly use
 * {@link BigDecimal} with {@link RoundingMode#HALF_UP} to 2 decimal places.</p>
 *
 * <p>Priority order:
 * 1. Active effective owner-specific commission override ({@link OwnerCommissionSetting})
 * 2. Active effective global commission configuration ({@link CommissionSetting})
 * 3. {@link PlatformSettings#getPlatformFeePercentage()} fallback
 * 4. Configured default ({@code app.commission.default-percentage}, default {@code 3.00%})</p>
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class CommissionCalculationService {

    public static final BigDecimal INITIAL_DEFAULT_PERCENTAGE = new BigDecimal("3.00");
    private static final BigDecimal ONE_HUNDRED = new BigDecimal("100");
    private static final BigDecimal MAX_COMMISSION_PERCENTAGE = new BigDecimal("50.00");

    private final CommissionSettingRepository commissionSettingRepository;
    private final OwnerCommissionSettingRepository ownerCommissionSettingRepository;
    private final CommissionRecordRepository commissionRecordRepository;
    private final PlatformSettingsRepository platformSettingsRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final AuditLogService auditLogService;
    private final TimeProvider timeProvider;

    @Value("${app.commission.default-percentage:3.00}")
    private BigDecimal configuredDefaultPercentage;

    public record EffectiveRate(
            BigDecimal percentage,
            CommissionSetting globalSetting,
            OwnerCommissionSetting ownerSetting,
            boolean ownerOverrideApplied
    ) {
    }

    public record CommissionBreakdown(
            BigDecimal grossAmount,
            BigDecimal commissionPercentage,
            BigDecimal commissionAmount,
            BigDecimal ownerAmount,
            CommissionSetting globalSetting,
            OwnerCommissionSetting ownerSetting,
            boolean ownerOverrideApplied
    ) {
    }

    /**
     * Resolves the commission percentage effective at {@code referenceTime} for {@code owner}.
     */
    @Transactional(readOnly = true)
    public EffectiveRate resolveEffectiveRate(TurfOwner owner, LocalDateTime referenceTime) {
        LocalDateTime effectiveAt = referenceTime != null ? referenceTime : timeProvider.nowDateTime();

        if (owner != null && owner.getId() != null) {
            List<OwnerCommissionSetting> ownerOverrides =
                    ownerCommissionSettingRepository.findActiveEffectiveForOwner(owner.getId(), effectiveAt);
            if (!ownerOverrides.isEmpty()) {
                OwnerCommissionSetting override = ownerOverrides.get(0);
                return new EffectiveRate(
                        override.getCommissionPercentage().setScale(2, RoundingMode.HALF_UP),
                        null,
                        override,
                        true
                );
            }
        }

        List<CommissionSetting> globalSettings = commissionSettingRepository.findActiveEffective(effectiveAt);
        if (!globalSettings.isEmpty()) {
            CommissionSetting active = globalSettings.get(0);
            return new EffectiveRate(
                    active.getGlobalCommissionPercentage().setScale(2, RoundingMode.HALF_UP),
                    active,
                    null,
                    false
            );
        }

        PlatformSettings settings = platformSettingsRepository.getSettings();
        if (settings != null && settings.getPlatformFeePercentage() != null) {
            return new EffectiveRate(
                    settings.getPlatformFeePercentage().setScale(2, RoundingMode.HALF_UP),
                    null,
                    null,
                    false
            );
        }

        BigDecimal fallback = configuredDefaultPercentage != null
                ? configuredDefaultPercentage.setScale(2, RoundingMode.HALF_UP)
                : INITIAL_DEFAULT_PERCENTAGE;
        return new EffectiveRate(fallback, null, null, false);
    }

    /**
     * Pure deterministic BigDecimal calculation using the currently applicable commission rate.
     */
    @Transactional(readOnly = true)
    public CommissionBreakdown calculateBreakdown(BigDecimal grossAmount, TurfOwner owner, LocalDateTime at) {
        if (grossAmount == null || grossAmount.compareTo(BigDecimal.ZERO) < 0) {
            throw new InvalidRequestException("Gross amount must be zero or positive");
        }
        EffectiveRate rate = resolveEffectiveRate(owner, at);
        return calculateWithRate(grossAmount, rate);
    }

    public CommissionBreakdown calculateWithRate(BigDecimal grossAmount, EffectiveRate rate) {
        BigDecimal gross = grossAmount.setScale(2, RoundingMode.HALF_UP);
        BigDecimal pct = rate.percentage().setScale(2, RoundingMode.HALF_UP);
        BigDecimal commission = gross.multiply(pct)
                .divide(ONE_HUNDRED, 2, RoundingMode.HALF_UP);
        BigDecimal ownerAmount = gross.subtract(commission)
                .max(BigDecimal.ZERO)
                .setScale(2, RoundingMode.HALF_UP);

        return new CommissionBreakdown(
                gross,
                pct,
                commission,
                ownerAmount,
                rate.globalSetting(),
                rate.ownerSetting(),
                rate.ownerOverrideApplied()
        );
    }

    /**
     * Computes and persists an immutable {@link CommissionRecord} snapshot for {@code booking}
     * if one does not already exist. Existing records are returned untouched so historical
     * bookings never change when admin alters future commission rates.
     */
    @Transactional
    public CommissionRecord getOrCreateSnapshotForBooking(Booking booking) {
        if (booking == null || booking.getId() == null) {
            throw new InvalidRequestException("Saved booking is required before recording commission");
        }
        Optional<CommissionRecord> existing = commissionRecordRepository.findByBookingId(booking.getId());
        if (existing.isPresent()) {
            return existing.get();
        }
        if (booking.getTurf() == null || booking.getTurf().getOwner() == null) {
            throw new InvalidRequestException("Turf owner missing on booking " + booking.getId());
        }

        TurfOwner owner = booking.getTurf().getOwner();
        LocalDateTime now = timeProvider.nowDateTime();
        BigDecimal baseAmount = booking.getFinalAmount() != null ? booking.getFinalAmount() : BigDecimal.ZERO;
        CommissionBreakdown breakdown = calculateBreakdown(baseAmount, owner, now);

        CommissionRecord record = CommissionRecord.builder()
                .booking(booking)
                .owner(owner)
                .commissionSetting(breakdown.globalSetting())
                .ownerCommissionSetting(breakdown.ownerSetting())
                .commissionPercentage(breakdown.commissionPercentage())
                .commissionAmount(breakdown.commissionAmount())
                .ownerAmount(breakdown.ownerAmount())
                .totalAmount(breakdown.grossAmount())
                .currency("INR")
                .calculatedAt(now)
                .build();

        booking.setPlatformCommission(breakdown.commissionAmount());
        booking.setOwnerShare(breakdown.ownerAmount());

        return commissionRecordRepository.save(record);
    }

    /**
     * Updates commission monetary amounts ONLY while a booking remains unpaid (e.g. reschedule before payment),
     * preserving the booking's locked percentage rate if a record already exists.
     */
    @Transactional
    public CommissionRecord recalculateUnpaidBookingCommission(Booking booking) {
        if (booking == null || booking.getId() == null) {
            throw new InvalidRequestException("Booking is required");
        }
        if (booking.getPaymentStatus() == PaymentStatus.PAID) {
            return commissionRecordRepository.findByBookingId(booking.getId())
                    .orElseThrow(() -> new InvalidRequestException("Paid booking commission cannot be modified"));
        }

        Optional<CommissionRecord> existingOpt = commissionRecordRepository.findByBookingId(booking.getId());
        if (existingOpt.isEmpty()) {
            return getOrCreateSnapshotForBooking(booking);
        }

        CommissionRecord existing = existingOpt.get();
        BigDecimal gross = (booking.getFinalAmount() != null ? booking.getFinalAmount() : BigDecimal.ZERO)
                .setScale(2, RoundingMode.HALF_UP);
        BigDecimal pct = existing.getCommissionPercentage().setScale(2, RoundingMode.HALF_UP);
        BigDecimal commission = gross.multiply(pct).divide(ONE_HUNDRED, 2, RoundingMode.HALF_UP);
        BigDecimal ownerAmount = gross.subtract(commission).max(BigDecimal.ZERO).setScale(2, RoundingMode.HALF_UP);

        existing.setTotalAmount(gross);
        existing.setCommissionAmount(commission);
        existing.setOwnerAmount(ownerAmount);
        existing.setCalculatedAt(timeProvider.nowDateTime());

        booking.setPlatformCommission(commission);
        booking.setOwnerShare(ownerAmount);

        return commissionRecordRepository.save(existing);
    }

    @Transactional(readOnly = true)
    public Optional<CommissionRecord> findByBookingId(UUID bookingId) {
        return commissionRecordRepository.findByBookingId(bookingId);
    }

    @Transactional
    public CommissionSetting updateGlobalCommission(
            BigDecimal newPercentage,
            LocalDateTime effectiveFrom,
            UUID actorUserId,
            String actorEmail,
            String notes) {
        BigDecimal validated = validatePercentage(newPercentage);
        LocalDateTime now = timeProvider.nowDateTime();
        LocalDateTime effective = effectiveFrom != null ? effectiveFrom : now;

        List<CommissionSetting> prevActive = commissionSettingRepository.findAllActiveOrdered();
        String previousValue = prevActive.isEmpty()
                ? getActiveGlobalCommissionPercentage().toPlainString()
                : prevActive.get(0).getGlobalCommissionPercentage().toPlainString();

        commissionSettingRepository.deactivateAllActive();

        CommissionSetting created = commissionSettingRepository.save(CommissionSetting.builder()
                .globalCommissionPercentage(validated)
                .effectiveFrom(effective)
                .isActive(true)
                .createdBy(actorEmail != null ? actorEmail : "ADMIN")
                .notes(notes)
                .build());

        PlatformSettings platformSettings = platformSettingsRepository.getSettings();
        if (platformSettings != null) {
            platformSettings.setPlatformFeePercentage(validated);
            platformSettingsRepository.save(platformSettings);
        }

        try {
            auditLogService.logAction(
                    actorUserId,
                    actorEmail != null ? actorEmail : "ADMIN",
                    "ADMIN",
                    "GLOBAL_COMMISSION_UPDATED",
                    "CommissionSetting",
                    created.getId(),
                    "percentage=" + previousValue,
                    "percentage=" + validated.toPlainString() + ", effectiveFrom=" + effective,
                    null,
                    null,
                    true,
                    null);
        } catch (Exception ex) {
            log.warn("Audit log write failed for GLOBAL_COMMISSION_UPDATED: {}", ex.getMessage());
        }

        log.info("Global platform commission updated from {}% to {}% by {}",
                previousValue, validated, actorEmail);
        return created;
    }

    /**
     * Synchronizes global commission history when updated via legacy PlatformSettings endpoint.
     */
    @Transactional
    public void syncFromPlatformSettings(BigDecimal newPercentage, String actorEmail) {
        if (newPercentage == null) {
            return;
        }
        BigDecimal validated = validatePercentage(newPercentage);
        List<CommissionSetting> active = commissionSettingRepository.findAllActiveOrdered();
        if (!active.isEmpty() && active.get(0).getGlobalCommissionPercentage().compareTo(validated) == 0) {
            return;
        }
        commissionSettingRepository.deactivateAllActive();
        commissionSettingRepository.save(CommissionSetting.builder()
                .globalCommissionPercentage(validated)
                .effectiveFrom(timeProvider.nowDateTime())
                .isActive(true)
                .createdBy(actorEmail != null ? actorEmail : "ADMIN")
                .notes("Synchronized from platform settings")
                .build());
    }

    @Transactional
    public OwnerCommissionSetting updateOwnerCommission(
            UUID ownerId,
            BigDecimal newPercentage,
            LocalDateTime effectiveFrom,
            UUID actorUserId,
            String actorEmail,
            String notes) {
        BigDecimal validated = validatePercentage(newPercentage);
        TurfOwner owner = turfOwnerRepository.findById(ownerId)
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "id", ownerId));

        LocalDateTime now = timeProvider.nowDateTime();
        LocalDateTime effective = effectiveFrom != null ? effectiveFrom : now;

        List<OwnerCommissionSetting> existing = ownerCommissionSettingRepository.findActiveEffectiveForOwner(ownerId, now);
        String oldValue = existing.isEmpty()
                ? "INHERITED_GLOBAL"
                : existing.get(0).getCommissionPercentage().toPlainString();

        ownerCommissionSettingRepository.deactivateAllActiveForOwner(ownerId);

        OwnerCommissionSetting created = ownerCommissionSettingRepository.save(OwnerCommissionSetting.builder()
                .owner(owner)
                .commissionPercentage(validated)
                .effectiveFrom(effective)
                .isActive(true)
                .createdBy(actorEmail != null ? actorEmail : "ADMIN")
                .notes(notes)
                .build());

        try {
            auditLogService.logAction(
                    actorUserId,
                    actorEmail != null ? actorEmail : "ADMIN",
                    "ADMIN",
                    "OWNER_COMMISSION_UPDATED",
                    "OwnerCommissionSetting",
                    created.getId(),
                    "ownerId=" + ownerId + ", percentage=" + oldValue,
                    "ownerId=" + ownerId + ", percentage=" + validated.toPlainString() + ", effectiveFrom=" + effective,
                    null,
                    null,
                    true,
                    null);
        } catch (Exception ex) {
            log.warn("Audit log write failed for OWNER_COMMISSION_UPDATED: {}", ex.getMessage());
        }

        return created;
    }

    @Transactional
    public void clearOwnerCommissionOverride(UUID ownerId, UUID actorUserId, String actorEmail, String notes) {
        TurfOwner owner = turfOwnerRepository.findById(ownerId)
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "id", ownerId));
        int deactivated = ownerCommissionSettingRepository.deactivateAllActiveForOwner(owner.getId());
        if (deactivated > 0) {
            try {
                auditLogService.logAction(
                        actorUserId,
                        actorEmail != null ? actorEmail : "ADMIN",
                        "ADMIN",
                        "OWNER_COMMISSION_OVERRIDE_CLEARED",
                        "TurfOwner",
                        ownerId,
                        "overrideActive=true",
                        "overrideActive=false (" + (notes != null ? notes : "reverted to global") + ")",
                        null,
                        null,
                        true,
                        null);
            } catch (Exception ex) {
                log.warn("Audit log write failed for OWNER_COMMISSION_OVERRIDE_CLEARED: {}", ex.getMessage());
            }
        }
    }

    @Transactional(readOnly = true)
    public BigDecimal getActiveGlobalCommissionPercentage() {
        return resolveEffectiveRate(null, timeProvider.nowDateTime()).percentage();
    }

    @Transactional(readOnly = true)
    public List<CommissionSetting> getGlobalCommissionHistory() {
        return commissionSettingRepository.findAllByOrderByEffectiveFromDescCreatedAtDesc();
    }

    @Transactional(readOnly = true)
    public List<OwnerCommissionSetting> getActiveOwnerOverrides() {
        return ownerCommissionSettingRepository.findAllActiveOverrides();
    }

    @Transactional(readOnly = true)
    public List<OwnerCommissionSetting> getOwnerCommissionHistory(UUID ownerId) {
        return ownerCommissionSettingRepository.findByOwnerIdOrderByEffectiveFromDescCreatedAtDesc(ownerId);
    }

    @Transactional(readOnly = true)
    public Page<CommissionRecord> getCommissionRecords(Pageable pageable) {
        return commissionRecordRepository.findAllByOrderByCalculatedAtDesc(pageable);
    }

    @Transactional(readOnly = true)
    public Page<CommissionRecord> getOwnerCommissionRecords(UUID ownerId, Pageable pageable) {
        return commissionRecordRepository.findByOwnerIdOrderByCalculatedAtDesc(ownerId, pageable);
    }

    private BigDecimal validatePercentage(BigDecimal value) {
        if (value == null) {
            throw new InvalidRequestException("Commission percentage is required");
        }
        if (value.compareTo(BigDecimal.ZERO) < 0 || value.compareTo(MAX_COMMISSION_PERCENTAGE) > 0) {
            throw new InvalidRequestException("Commission percentage must be between 0.00% and 50.00%");
        }
        return value.setScale(2, RoundingMode.HALF_UP);
    }
}
