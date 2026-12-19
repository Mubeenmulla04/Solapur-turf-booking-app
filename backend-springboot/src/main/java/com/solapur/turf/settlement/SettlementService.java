package com.solapur.turf.settlement;

import com.solapur.turf.admin.AuditLogService;
import com.solapur.turf.admin.PlatformSettings;
import com.solapur.turf.admin.PlatformSettingsRepository;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.commission.CommissionCalculationService;
import com.solapur.turf.commission.CommissionRecord;
import com.solapur.turf.commission.CommissionRecordRepository;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.PageResponse;
import com.solapur.turf.common.ResourceNotFoundException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.refund.RefundRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerDto;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserDto;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class SettlementService {

    private final SettlementRepository settlementRepository;
    private final SettlementItemRepository settlementItemRepository;
    private final BookingRepository bookingRepository;
    private final RefundRepository refundRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final PlatformSettingsRepository settingsRepository;
    private final CommissionRecordRepository commissionRecordRepository;
    private final SettlementRecordRepository settlementRecordRepository;
    private final VendorAccountRepository vendorAccountRepository;
    private final CommissionCalculationService commissionCalculationService;
    private final AuditLogService auditLogService;
    private final TimeProvider timeProvider;
    private final Environment environment;

    @Value("${settlement.gateway-fee-percentage:2.0}")
    private BigDecimal gatewayFeePercentage;

    @Transactional(readOnly = true)
    public List<SettlementDto> getPendingSettlements() {
        return settlementRepository.findByStatus(SettlementStatus.PENDING)
                .stream()
                .map(this::mapToDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<SettlementDto> getAllSettlements() {
        return settlementRepository.findAll(Sort.by(Sort.Direction.DESC, "periodStart", "createdAt"))
                .stream()
                .map(this::mapToDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<SettlementDto> getOwnerSettlements(UUID ownerId) {
        return settlementRepository.findByOwnerIdOrderByPeriodStartDesc(ownerId)
                .stream()
                .map(this::mapToDto)
                .toList();
    }

    @Transactional
    public SettlementDto markAsProcessed(UUID id, Map<String, String> data) {
        Settlement settlement = settlementRepository.findByIdForUpdate(id)
                .orElseThrow(() -> new ApiException("Settlement not found", HttpStatus.NOT_FOUND));

        if (settlement.getStatus() != SettlementStatus.PENDING) {
            throw new ApiException("Only pending settlements can be completed", HttpStatus.BAD_REQUEST);
        }

        String bankTransactionId = data != null ? data.get("bankTransactionId") : null;
        if (bankTransactionId == null || bankTransactionId.trim().isEmpty()) {
            throw new ApiException("Bank transaction / payout reference is required", HttpStatus.BAD_REQUEST);
        }

        String normalizedMode = resolvePayoutMode();
        if ("SIMULATED_DEV".equals(normalizedMode) && !bankTransactionId.trim().toUpperCase().startsWith("SIM-")) {
            bankTransactionId = "SIM-" + bankTransactionId.trim();
        }

        settlement.setPayoutMode(normalizedMode);
        settlement.setStatus(SettlementStatus.COMPLETED);
        settlement.setBankReference(bankTransactionId.trim());
        settlement.setProcessedAt(timeProvider.nowDateTime());
        Settlement saved = settlementRepository.save(settlement);

        TurfOwner owner = settlement.getOwner();
        if (owner != null) {
            BigDecimal currentPending = owner.getPendingSettlement() != null ? owner.getPendingSettlement() : BigDecimal.ZERO;
            BigDecimal currentEarnings = owner.getTotalEarnings() != null ? owner.getTotalEarnings() : BigDecimal.ZERO;
            owner.setPendingSettlement(currentPending.subtract(settlement.getSettlementAmount()).max(BigDecimal.ZERO));
            owner.setTotalEarnings(currentEarnings.add(settlement.getSettlementAmount()));
            turfOwnerRepository.save(owner);
        }

        auditSettlementAction("SETTLEMENT_COMPLETED", saved, "ref=" + saved.getBankReference());
        return mapToDto(saved);
    }

    @Scheduled(cron = "0 0 0 1 * ?", zone = "Asia/Kolkata")
    @Transactional
    public void generateMonthlySettlements() {
        YearMonth lastMonth = YearMonth.now(timeProvider.zoneId()).minusMonths(1);
        generateSettlementsForPeriod(lastMonth.atDay(1), lastMonth.atEndOfMonth());
    }

    @Transactional
    public List<SettlementDto> generateSettlementsForPeriod(LocalDate startDate, LocalDate endDate) {
        if (startDate == null || endDate == null || endDate.isBefore(startDate)) {
            throw new ApiException("Invalid settlement period", HttpStatus.BAD_REQUEST);
        }
        List<TurfOwner> owners = turfOwnerRepository.findAll();
        List<SettlementDto> created = new ArrayList<>();
        for (TurfOwner owner : owners) {
            SettlementDto dto = generateSettlementForOwner(owner, startDate, endDate);
            if (dto != null) {
                created.add(dto);
            }
        }
        return created;
    }

    @Transactional
    public SettlementDto generateSettlementForOwner(TurfOwner owner, LocalDate startDate, LocalDate endDate) {
        if (settlementRepository.existsByOwnerIdAndPeriodStartAndPeriodEnd(owner.getId(), startDate, endDate)) {
            return null;
        }

        List<Booking> eligibleBookings = bookingRepository.findUnsettledCompletedBookings(owner.getId(), startDate, endDate);

        if (eligibleBookings.isEmpty()) {
            return null;
        }

        List<UUID> bookingIds = eligibleBookings.stream().map(Booking::getId).toList();
        Map<UUID, BigDecimal> refundedByBooking = new java.util.HashMap<>();
        for (Object[] row : refundRepository.sumProcessedGroupedByBookingIds(bookingIds)) {
            if (row[0] instanceof UUID id && row[1] instanceof BigDecimal sum) {
                refundedByBooking.put(id, sum);
            }
        }

        List<CommissionRecord> commissionRecords = commissionRecordRepository.findByBookingIdIn(bookingIds);
        Map<UUID, CommissionRecord> commissionByBooking = new java.util.HashMap<>();
        for (CommissionRecord record : commissionRecords) {
            commissionByBooking.put(record.getBooking().getId(), record);
        }

        PlatformSettings settings = settingsRepository.getSettings();
        BigDecimal fallbackPct = (settings != null && settings.getPlatformFeePercentage() != null)
                ? settings.getPlatformFeePercentage()
                : new BigDecimal("3.00");
        BigDecimal gwFeeRate = (gatewayFeePercentage != null ? gatewayFeePercentage : new BigDecimal("2.0"))
                .divide(BigDecimal.valueOf(100), 4, RoundingMode.HALF_UP);

        BigDecimal totalGross = BigDecimal.ZERO;
        BigDecimal totalRefunds = BigDecimal.ZERO;
        BigDecimal totalCommission = BigDecimal.ZERO;
        BigDecimal totalGatewayFee = BigDecimal.ZERO;
        BigDecimal totalNet = BigDecimal.ZERO;

        List<SettlementItem> items = new ArrayList<>();
        for (Booking booking : eligibleBookings) {
            BigDecimal gross = booking.getFinalAmount() != null
                    ? booking.getFinalAmount().setScale(2, RoundingMode.HALF_UP)
                    : BigDecimal.ZERO;
            BigDecimal refunded = safeAmount(refundedByBooking.get(booking.getId()))
                    .setScale(2, RoundingMode.HALF_UP);
            BigDecimal netRevenue = gross.subtract(refunded).max(BigDecimal.ZERO);

            CommissionRecord lockedRecord = commissionByBooking.get(booking.getId());
            BigDecimal commission;
            if (lockedRecord != null) {
                if (refunded.compareTo(BigDecimal.ZERO) == 0
                        && gross.compareTo(lockedRecord.getTotalAmount().setScale(2, RoundingMode.HALF_UP)) == 0) {
                    commission = lockedRecord.getCommissionAmount().setScale(2, RoundingMode.HALF_UP);
                } else {
                    BigDecimal lockedRate = lockedRecord.getCommissionPercentage()
                            .divide(BigDecimal.valueOf(100), 4, RoundingMode.HALF_UP);
                    commission = netRevenue.multiply(lockedRate).setScale(2, RoundingMode.HALF_UP);
                }
            } else if (booking.getPlatformCommission() != null
                    && booking.getPlatformCommission().compareTo(BigDecimal.ZERO) > 0
                    && gross.compareTo(BigDecimal.ZERO) > 0) {
                BigDecimal legacyRate = booking.getPlatformCommission()
                        .divide(gross, 4, RoundingMode.HALF_UP);
                commission = netRevenue.multiply(legacyRate).setScale(2, RoundingMode.HALF_UP);
            } else {
                BigDecimal fallbackRate = fallbackPct.divide(BigDecimal.valueOf(100), 4, RoundingMode.HALF_UP);
                commission = netRevenue.multiply(fallbackRate).setScale(2, RoundingMode.HALF_UP);
            }

            BigDecimal gwFee = netRevenue.multiply(gwFeeRate).setScale(2, RoundingMode.HALF_UP);
            BigDecimal itemNet = netRevenue.subtract(commission).subtract(gwFee).max(BigDecimal.ZERO);

            totalGross = totalGross.add(gross);
            totalRefunds = totalRefunds.add(refunded);
            totalCommission = totalCommission.add(commission);
            totalGatewayFee = totalGatewayFee.add(gwFee);
            totalNet = totalNet.add(itemNet);

            items.add(SettlementItem.builder()
                    .booking(booking)
                    .grossAmount(gross)
                    .refundedAmount(refunded)
                    .commissionAmount(commission)
                    .gatewayFee(gwFee)
                    .netAmount(itemNet)
                    .build());
        }

        if (totalNet.compareTo(BigDecimal.ZERO) <= 0) {
            return null;
        }

        Settlement settlement = Settlement.builder()
                .owner(owner)
                .periodStart(startDate)
                .periodEnd(endDate)
                .totalBookings(eligibleBookings.size())
                .totalRevenue(totalGross.setScale(2, RoundingMode.HALF_UP))
                .totalRefunds(totalRefunds.setScale(2, RoundingMode.HALF_UP))
                .platformCommission(totalCommission.setScale(2, RoundingMode.HALF_UP))
                .commissionAmount(totalCommission.setScale(2, RoundingMode.HALF_UP))
                .transactionFee(totalGatewayFee.setScale(2, RoundingMode.HALF_UP))
                .gatewayFee(totalGatewayFee.setScale(2, RoundingMode.HALF_UP))
                .settlementAmount(totalNet.setScale(2, RoundingMode.HALF_UP))
                .payoutMode(resolvePayoutMode())
                .status(SettlementStatus.PENDING)
                .generatedAt(timeProvider.nowDateTime())
                .build();

        Settlement savedSettlement = settlementRepository.save(settlement);

        for (SettlementItem item : items) {
            item.setSettlement(savedSettlement);
            item.getBooking().setSettlementId(savedSettlement.getId());
        }
        settlementItemRepository.saveAll(items);
        bookingRepository.saveAll(eligibleBookings);

        BigDecimal pending = owner.getPendingSettlement() != null ? owner.getPendingSettlement() : BigDecimal.ZERO;
        owner.setPendingSettlement(pending.add(savedSettlement.getSettlementAmount()));
        turfOwnerRepository.save(owner);

        auditSettlementAction("SETTLEMENT_GENERATED", savedSettlement,
                "bookings=" + eligibleBookings.size() + ", net=" + savedSettlement.getSettlementAmount());

        return mapToDto(savedSettlement);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> getSettlementStats() {
        return Map.of(
                "pendingCount", settlementRepository.countByStatus(SettlementStatus.PENDING),
                "completedCount", settlementRepository.countByStatus(SettlementStatus.COMPLETED),
                "failedCount", settlementRepository.countByStatus(SettlementStatus.FAILED),
                "totalProcessed", settlementRepository.countByStatus(SettlementStatus.COMPLETED),
                "pendingAmount", safeAmount(settlementRepository.sumSettlementAmountByStatus(SettlementStatus.PENDING)),
                "totalAmount", safeAmount(settlementRepository.sumSettlementAmountByStatus(SettlementStatus.COMPLETED)),
                "payoutMode", resolvePayoutMode()
        );
    }

    private String resolvePayoutMode() {
        boolean isProd = Arrays.stream(environment.getActiveProfiles())
                .anyMatch(p -> "prod".equalsIgnoreCase(p) || "production".equalsIgnoreCase(p));
        return isProd ? "MANUAL_BANK_TRANSFER" : "SIMULATED_DEV";
    }

    @Transactional(readOnly = true)
    public PageResponse<SettlementRecordDto> getOwnerSettlementRecords(User ownerUser, int page, int limit) {
        TurfOwner owner = turfOwnerRepository.findByUserId(ownerUser.getId())
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "userId", ownerUser.getId()));
        Pageable pageable = PageRequest.of(Math.max(0, page - 1), Math.max(1, limit));
        return new PageResponse<>(settlementRecordRepository
                .findByVendorTurfOwnerIdOrderByCreatedAtDesc(owner.getId(), pageable)
                .map(this::mapRecordToDto));
    }

    @Transactional(readOnly = true)
    public PageResponse<SettlementRecordDto> getAdminSettlementRecords(int page, int limit) {
        Pageable pageable = PageRequest.of(Math.max(0, page - 1), Math.max(1, limit));
        return new PageResponse<>(settlementRecordRepository
                .findAllByOrderByCreatedAtDesc(pageable)
                .map(this::mapRecordToDto));
    }

    @Transactional(readOnly = true)
    public SettlementRecordDto getOwnerSettlementRecordById(User ownerUser, UUID settlementRecordId) {
        TurfOwner owner = turfOwnerRepository.findByUserId(ownerUser.getId())
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "userId", ownerUser.getId()));
        SettlementRecord record = settlementRecordRepository.findById(settlementRecordId)
                .orElseThrow(() -> new ApiException("Settlement record not found", HttpStatus.NOT_FOUND));
        if (record.getVendor() == null || record.getVendor().getTurfOwner() == null
                || !record.getVendor().getTurfOwner().getId().equals(owner.getId())) {
            throw new ApiException("You do not have access to this settlement record", HttpStatus.FORBIDDEN);
        }
        return mapRecordToDto(record);
    }

    @Transactional(readOnly = true)
    public OwnerEarningsResponse getOwnerEarnings(User ownerUser) {
        TurfOwner owner = turfOwnerRepository.findByUserId(ownerUser.getId())
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "userId", ownerUser.getId()));

        List<Booking> bookings = bookingRepository.findAllByTurfOwnerId(owner.getId());
        long paidCount = 0;
        BigDecimal gross = BigDecimal.ZERO;
        BigDecimal commissions = BigDecimal.ZERO;
        BigDecimal netShare = BigDecimal.ZERO;
        BigDecimal refunded = BigDecimal.ZERO;

        for (Booking b : bookings) {
            boolean isPaid = b.getPaymentStatus() == com.solapur.turf.payment.PaymentStatus.PAID
                    || b.getPaymentStatus() == com.solapur.turf.payment.PaymentStatus.COMPLETED
                    || b.getPaymentStatus() == com.solapur.turf.payment.PaymentStatus.REFUNDED;
            if (isPaid) {
                paidCount++;
                gross = gross.add(safeAmount(b.getFinalAmount()));
                commissions = commissions.add(safeAmount(b.getPlatformCommission()));
                netShare = netShare.add(safeAmount(b.getOwnerShare()));
                refunded = refunded.add(safeAmount(b.getRefundAmount()));
            }
        }

        List<SettlementRecord> cfRecords = settlementRecordRepository.findByVendorTurfOwnerIdOrderByCreatedAtDesc(owner.getId());
        BigDecimal cfSettled = cfRecords.stream()
                .filter(r -> r.getSettlementStatus() == CashfreeSettlementStatus.SETTLED)
                .map(r -> safeAmount(r.getSettlementAmount()))
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal cfPending = cfRecords.stream()
                .filter(r -> r.getSettlementStatus() == CashfreeSettlementStatus.PENDING
                        || r.getSettlementStatus() == CashfreeSettlementStatus.PROCESSING)
                .map(r -> safeAmount(r.getSettlementAmount()))
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        VendorStatusResponse vendorStatus = vendorAccountRepository.findByTurfOwnerId(owner.getId())
                .map(v -> VendorStatusResponse.builder()
                        .id(v.getId())
                        .ownerId(owner.getId())
                        .businessName(owner.getBusinessName())
                        .provider(v.getProvider())
                        .providerVendorId(v.getProviderVendorId())
                        .onboardingStatus(v.getOnboardingStatus())
                        .kycStatus(v.getKycStatus())
                        .settlementEligibility(v.getSettlementEligibility())
                        .eligibleForAutoSplit(v.isEligibleForAutoSplit())
                        .bankVerified(v.isBankVerified())
                        .settlementStatus(v.getSettlementStatus())
                        .scheduleOption(v.getScheduleOption())
                        .rejectionReason(v.getRejectionReason())
                        .createdAt(v.getCreatedAt())
                        .updatedAt(v.getUpdatedAt())
                        .build())
                .orElse(VendorStatusResponse.builder()
                        .ownerId(owner.getId())
                        .businessName(owner.getBusinessName())
                        .provider("CASHFREE")
                        .onboardingStatus(VendorOnboardingStatus.NOT_STARTED)
                        .kycStatus(VendorKycStatus.NOT_SUBMITTED)
                        .settlementEligibility(VendorSettlementEligibility.NOT_ELIGIBLE)
                        .eligibleForAutoSplit(false)
                        .bankVerified(false)
                        .settlementStatus("PENDING")
                        .scheduleOption(1)
                        .build());

        BigDecimal effectivePct = commissionCalculationService
                .resolveEffectiveRate(owner, timeProvider.nowDateTime())
                .percentage();

        return OwnerEarningsResponse.builder()
                .ownerId(owner.getId())
                .businessName(owner.getBusinessName())
                .totalPaidBookings(paidCount)
                .grossBookingAmount(gross.setScale(2, RoundingMode.HALF_UP))
                .totalCommissionDeducted(commissions.setScale(2, RoundingMode.HALF_UP))
                .netOwnerEarnings(netShare.setScale(2, RoundingMode.HALF_UP))
                .pendingSettlementAmount(safeAmount(owner.getPendingSettlement()).add(cfPending).setScale(2, RoundingMode.HALF_UP))
                .completedSettlementAmount(safeAmount(owner.getTotalEarnings()).add(cfSettled).setScale(2, RoundingMode.HALF_UP))
                .totalRefundedAmount(refunded.setScale(2, RoundingMode.HALF_UP))
                .effectiveCommissionPercentage(effectivePct)
                .vendorStatus(vendorStatus)
                .build();
    }

    private SettlementRecordDto mapRecordToDto(SettlementRecord r) {
        TurfOwner owner = r.getVendor() != null ? r.getVendor().getTurfOwner() : null;
        return SettlementRecordDto.builder()
                .id(r.getId())
                .ownerId(owner != null ? owner.getId() : null)
                .ownerBusinessName(owner != null ? owner.getBusinessName() : null)
                .providerVendorId(r.getVendor() != null ? r.getVendor().getProviderVendorId() : null)
                .providerSettlementId(r.getProviderSettlementId())
                .settlementAmount(r.getSettlementAmount())
                .settlementStatus(r.getSettlementStatus())
                .settlementDate(r.getSettlementDate())
                .utr(r.getUtr())
                .periodStart(r.getPeriodStart())
                .periodEnd(r.getPeriodEnd())
                .createdAt(r.getCreatedAt())
                .build();
    }

    private BigDecimal safeAmount(BigDecimal value) {
        return value != null ? value : BigDecimal.ZERO;
    }

    private void auditSettlementAction(String action, Settlement s, String details) {
        try {
            UUID userId = s.getOwner() != null && s.getOwner().getUser() != null ? s.getOwner().getUser().getId() : null;
            auditLogService.logAction(userId, "ADMIN", "ADMIN", action, "SETTLEMENT", s.getId(),
                    null, details, null, null, true, null);
        } catch (Exception e) {
            log.debug("Audit log write skipped: {}", e.getMessage());
        }
    }

    private SettlementDto mapToDto(Settlement s) {
        TurfOwnerDto turfOwnerDto = null;
        if (s.getOwner() != null) {
            UserDto userDto = null;
            if (s.getOwner().getUser() != null) {
                userDto = UserDto.builder()
                        .userId(s.getOwner().getUser().getId().toString())
                        .fullName(s.getOwner().getUser().getFullName())
                        .email(s.getOwner().getUser().getEmail())
                        .phone(s.getOwner().getUser().getPhone())
                        .role(s.getOwner().getUser().getRole())
                        .build();
            }

            turfOwnerDto = TurfOwnerDto.builder()
                    .id(s.getOwner().getId())
                    .user(userDto)
                    .businessName(s.getOwner().getBusinessName())
                    .bankAccountNumber(s.getOwner().getBankAccountNumber())
                    .bankIfsc(s.getOwner().getIfscCode())
                    .build();
        }

        return SettlementDto.builder()
                .id(s.getId())
                .ownerId(s.getOwner() != null ? s.getOwner().getId() : null)
                .turfOwner(turfOwnerDto)
                .periodStart(s.getPeriodStart())
                .periodEnd(s.getPeriodEnd())
                .totalBookings(s.getTotalBookings())
                .totalRevenue(s.getTotalRevenue())
                .totalRefunds(s.getTotalRefunds())
                .settlementAmount(s.getSettlementAmount())
                .commissionAmount(s.getCommissionAmount())
                .transactionFee(s.getTransactionFee())
                .gatewayFee(s.getGatewayFee())
                .payoutMode(s.getPayoutMode())
                .status(s.getStatus())
                .bankReference(s.getBankReference())
                .generatedAt(s.getGeneratedAt())
                .processedAt(s.getProcessedAt())
                .build();
    }
}
