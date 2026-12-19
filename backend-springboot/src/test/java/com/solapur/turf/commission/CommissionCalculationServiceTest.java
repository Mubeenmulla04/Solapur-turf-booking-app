package com.solapur.turf.commission;

import com.solapur.turf.admin.AuditLogService;
import com.solapur.turf.admin.PlatformSettings;
import com.solapur.turf.admin.PlatformSettingsRepository;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.common.InvalidRequestException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class CommissionCalculationServiceTest {

    @Mock
    private CommissionSettingRepository commissionSettingRepository;
    @Mock
    private OwnerCommissionSettingRepository ownerCommissionSettingRepository;
    @Mock
    private CommissionRecordRepository commissionRecordRepository;
    @Mock
    private PlatformSettingsRepository platformSettingsRepository;
    @Mock
    private TurfOwnerRepository turfOwnerRepository;
    @Mock
    private AuditLogService auditLogService;

    private TimeProvider timeProvider;
    private CommissionCalculationService service;

    @BeforeEach
    void setUp() {
        timeProvider = new TimeProvider("Asia/Kolkata");
        service = new CommissionCalculationService(
                commissionSettingRepository,
                ownerCommissionSettingRepository,
                commissionRecordRepository,
                platformSettingsRepository,
                turfOwnerRepository,
                auditLogService,
                timeProvider);
        ReflectionTestUtils.setField(service, "configuredDefaultPercentage", new BigDecimal("3.00"));
    }

    @Test
    void calculatesInitial3PercentSplitCorrectlyFor1000Inr() {
        TurfOwner owner = TurfOwner.builder().id(UUID.randomUUID()).build();
        when(ownerCommissionSettingRepository.findActiveEffectiveForOwner(any(), any())).thenReturn(List.of());
        when(commissionSettingRepository.findActiveEffective(any())).thenReturn(List.of());
        when(platformSettingsRepository.getSettings()).thenReturn(null);

        CommissionCalculationService.CommissionBreakdown result = service.calculateBreakdown(
                new BigDecimal("1000.00"), owner, LocalDateTime.now());

        assertEquals(new BigDecimal("3.00"), result.commissionPercentage());
        assertEquals(new BigDecimal("30.00"), result.commissionAmount());
        assertEquals(new BigDecimal("970.00"), result.ownerAmount());
        assertFalse(result.ownerOverrideApplied());
    }

    @Test
    void appliesOwnerOverrideBeforeGlobalCommission() {
        UUID ownerId = UUID.randomUUID();
        TurfOwner owner = TurfOwner.builder().id(ownerId).build();
        OwnerCommissionSetting override = OwnerCommissionSetting.builder()
                .id(UUID.randomUUID())
                .owner(owner)
                .commissionPercentage(new BigDecimal("2.50"))
                .effectiveFrom(LocalDateTime.now().minusDays(1))
                .isActive(true)
                .build();

        when(ownerCommissionSettingRepository.findActiveEffectiveForOwner(eq(ownerId), any()))
                .thenReturn(List.of(override));

        CommissionCalculationService.CommissionBreakdown result = service.calculateBreakdown(
                new BigDecimal("1000.00"), owner, LocalDateTime.now());

        assertEquals(new BigDecimal("2.50"), result.commissionPercentage());
        assertEquals(new BigDecimal("25.00"), result.commissionAmount());
        assertEquals(new BigDecimal("975.00"), result.ownerAmount());
        assertTrue(result.ownerOverrideApplied());
        verify(commissionSettingRepository, never()).findActiveEffective(any());
    }

    @Test
    void preservesExistingSnapshotAndNeverRecalculatesPaidBooking() {
        UUID bookingId = UUID.randomUUID();
        TurfOwner owner = TurfOwner.builder().id(UUID.randomUUID()).build();
        TurfListing turf = TurfListing.builder().id(UUID.randomUUID()).owner(owner).build();
        Booking booking = Booking.builder()
                .id(bookingId)
                .turf(turf)
                .finalAmount(new BigDecimal("1000.00"))
                .paymentStatus(PaymentStatus.PAID)
                .build();

        CommissionRecord historical = CommissionRecord.builder()
                .id(UUID.randomUUID())
                .booking(booking)
                .owner(owner)
                .commissionPercentage(new BigDecimal("3.00"))
                .commissionAmount(new BigDecimal("30.00"))
                .ownerAmount(new BigDecimal("970.00"))
                .totalAmount(new BigDecimal("1000.00"))
                .currency("INR")
                .calculatedAt(LocalDateTime.now().minusDays(2))
                .build();

        when(commissionRecordRepository.findByBookingId(bookingId)).thenReturn(Optional.of(historical));

        CommissionRecord returned = service.getOrCreateSnapshotForBooking(booking);
        assertSame(historical, returned);
        assertEquals(new BigDecimal("30.00"), returned.getCommissionAmount());
        assertEquals(new BigDecimal("970.00"), returned.getOwnerAmount());
        verify(commissionRecordRepository, never()).save(any());

        CommissionRecord paidGuard = service.recalculateUnpaidBookingCommission(booking);
        assertSame(historical, paidGuard);
        verify(commissionRecordRepository, never()).save(any());
    }

    @Test
    void syncsGlobalSettingAndValidatesCommissionBounds() {
        PlatformSettings settings = PlatformSettings.builder()
                .id(UUID.randomUUID())
                .platformFeePercentage(new BigDecimal("3.00"))
                .build();
        when(commissionSettingRepository.findAllActiveOrdered()).thenReturn(List.of());
        when(commissionSettingRepository.save(any())).thenAnswer(inv -> {
            CommissionSetting s = inv.getArgument(0);
            s.setId(UUID.randomUUID());
            return s;
        });
        when(platformSettingsRepository.getSettings()).thenReturn(settings);

        assertThrows(InvalidRequestException.class, () ->
                service.updateGlobalCommission(new BigDecimal("-1.00"), null, UUID.randomUUID(), "admin@test", "bad"));
        assertThrows(InvalidRequestException.class, () ->
                service.updateGlobalCommission(new BigDecimal("55.00"), null, UUID.randomUUID(), "admin@test", "too high"));

        CommissionSetting updated = service.updateGlobalCommission(
                new BigDecimal("4.50"), null, UUID.randomUUID(), "admin@test", "Updated rate");

        assertEquals(new BigDecimal("4.50"), updated.getGlobalCommissionPercentage());
        assertEquals(new BigDecimal("4.50"), settings.getPlatformFeePercentage());
        verify(commissionSettingRepository).deactivateAllActive();
        verify(platformSettingsRepository).save(settings);
    }
}
