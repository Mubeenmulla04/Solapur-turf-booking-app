package com.solapur.turf.payment;

import com.solapur.turf.booking.Booking;
import com.solapur.turf.commission.CommissionRecord;
import com.solapur.turf.settlement.VendorAccount;
import com.solapur.turf.settlement.VendorAccountRepository;
import com.solapur.turf.turf.TurfOwner;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Optional;

@Service
@RequiredArgsConstructor
@Slf4j
public class CashfreeEasySplitService {

    private final VendorAccountRepository vendorAccountRepository;
    private final PaymentSplitRepository paymentSplitRepository;
    private final CashfreeApiClient cashfreeApiClient;

    /**
     * Resolves inline {@code order_splits} instructions for Cashfree {@code POST /pg/orders}
     * strictly when the turf owner has an active, KYC-verified Cashfree Easy Split vendor account.
     */
    @Transactional(readOnly = true)
    public List<CashfreeApiClient.SplitInstruction> buildOrderSplitsIfEligible(
            TurfOwner owner,
            CommissionRecord commissionRecord) {
        if (owner == null || commissionRecord == null
                || commissionRecord.getOwnerAmount() == null
                || commissionRecord.getOwnerAmount().compareTo(BigDecimal.ZERO) <= 0) {
            return List.of();
        }
        Optional<VendorAccount> vendorOpt = vendorAccountRepository.findByTurfOwnerId(owner.getId());
        if (vendorOpt.isEmpty() || !vendorOpt.get().isEligibleForAutoSplit()) {
            return List.of();
        }
        return List.of(new CashfreeApiClient.SplitInstruction(
                vendorOpt.get().getProviderVendorId(),
                commissionRecord.getOwnerAmount().setScale(2, RoundingMode.HALF_UP)
        ));
    }

    /**
     * Records initial split expectation right after Cashfree order creation when an eligible vendor exists.
     */
    @Transactional
    public Optional<PaymentSplit> recordInitialSplitExpectation(
            Booking booking,
            PaymentOrder order,
            CommissionRecord commissionRecord,
            boolean includedInOrderCreate) {
        if (booking == null || booking.getTurf() == null || booking.getTurf().getOwner() == null || commissionRecord == null) {
            return Optional.empty();
        }
        Optional<VendorAccount> vendorOpt = vendorAccountRepository.findByTurfOwnerId(booking.getTurf().getOwner().getId());
        if (vendorOpt.isEmpty()) {
            return Optional.empty();
        }
        VendorAccount vendor = vendorOpt.get();
        Optional<PaymentSplit> existing = paymentSplitRepository.findByProviderOrderIdAndVendorId(
                order.getProviderOrderId(), vendor.getId());
        if (existing.isPresent()) {
            return existing;
        }

        SplitStatus initialStatus = (includedInOrderCreate && vendor.isEligibleForAutoSplit())
                ? SplitStatus.SCHEDULED
                : SplitStatus.NOT_APPLICABLE;

        PaymentSplit split = PaymentSplit.builder()
                .booking(booking)
                .paymentOrder(order)
                .providerOrderId(order.getProviderOrderId())
                .vendor(vendor)
                .ownerAmount(commissionRecord.getOwnerAmount().setScale(2, RoundingMode.HALF_UP))
                .platformAmount(commissionRecord.getCommissionAmount().setScale(2, RoundingMode.HALF_UP))
                .splitStatus(initialStatus)
                .providerReference(includedInOrderCreate ? "INLINE_" + order.getProviderOrderId() : null)
                .errorMessage(initialStatus == SplitStatus.NOT_APPLICABLE
                        ? "Owner Easy Split vendor is not ACTIVE/VERIFIED yet; deferred to manual/post-KYC settlement"
                        : null)
                .build();

        return Optional.of(paymentSplitRepository.save(split));
    }

    /**
     * Allocates or confirms Easy Split allocation strictly after verified backend payment capture.
     */
    @Transactional
    public Optional<PaymentSplit> finalizeSplitAfterPayment(
            Booking booking,
            PaymentOrder order,
            CommissionRecord commissionRecord) {
        if (booking == null || booking.getTurf() == null || booking.getTurf().getOwner() == null || commissionRecord == null) {
            return Optional.empty();
        }
        Optional<VendorAccount> vendorOpt = vendorAccountRepository.findByTurfOwnerId(booking.getTurf().getOwner().getId());
        if (vendorOpt.isEmpty()) {
            log.info("Owner {} has no Cashfree vendor account yet; booking {} payout stays eligible for manual/deferred settlement",
                    booking.getTurf().getOwner().getId(), booking.getId());
            return Optional.empty();
        }

        VendorAccount vendor = vendorOpt.get();
        PaymentSplit split = paymentSplitRepository.findByProviderOrderIdAndVendorId(
                        order.getProviderOrderId(), vendor.getId())
                .orElseGet(() -> PaymentSplit.builder()
                        .booking(booking)
                        .paymentOrder(order)
                        .providerOrderId(order.getProviderOrderId())
                        .vendor(vendor)
                        .ownerAmount(commissionRecord.getOwnerAmount().setScale(2, RoundingMode.HALF_UP))
                        .platformAmount(commissionRecord.getCommissionAmount().setScale(2, RoundingMode.HALF_UP))
                        .splitStatus(SplitStatus.PENDING)
                        .build());

        if (split.getSplitStatus() == SplitStatus.ALLOCATED) {
            return Optional.of(split);
        }

        if (!vendor.isEligibleForAutoSplit()) {
            split.setSplitStatus(SplitStatus.NOT_APPLICABLE);
            split.setErrorMessage("Owner Cashfree Easy Split KYC/activation incomplete ("
                    + vendor.getOnboardingStatus() + "/" + vendor.getKycStatus() + ")");
            return Optional.of(paymentSplitRepository.save(split));
        }

        if (split.getSplitStatus() == SplitStatus.SCHEDULED
                && split.getProviderReference() != null
                && split.getProviderReference().startsWith("INLINE_")) {
            // Split already attached on Cashfree POST /pg/orders creation
            split.setSplitStatus(SplitStatus.ALLOCATED);
            split.setErrorMessage(null);
            return Optional.of(paymentSplitRepository.save(split));
        }

        // Vendor became eligible after order creation — allocate deferred split explicitly
        try {
            String ref = cashfreeApiClient.createDeferredOrderSplit(
                    order.getProviderOrderId(),
                    List.of(new CashfreeApiClient.SplitInstruction(
                            vendor.getProviderVendorId(),
                            commissionRecord.getOwnerAmount().setScale(2, RoundingMode.HALF_UP))),
                    "split-" + order.getProviderOrderId());
            split.setSplitStatus(SplitStatus.ALLOCATED);
            split.setProviderReference(ref);
            split.setErrorMessage(null);
        } catch (Exception ex) {
            log.warn("Cashfree deferred split failed for order {}: {}", order.getProviderOrderId(), ex.getMessage());
            split.setSplitStatus(SplitStatus.FAILED);
            split.setErrorMessage(ex.getMessage());
        }
        return Optional.of(paymentSplitRepository.save(split));
    }

    /**
     * Computes proportional owner vendor deduction for Cashfree {@code refund_splits}.
     */
    @Transactional(readOnly = true)
    public List<CashfreeApiClient.SplitInstruction> computeRefundSplits(
            Booking booking,
            BigDecimal refundAmount) {
        if (booking == null || refundAmount == null || refundAmount.compareTo(BigDecimal.ZERO) <= 0) {
            return List.of();
        }
        Optional<PaymentSplit> splitOpt = paymentSplitRepository.findFirstByBookingIdOrderByCreatedAtDesc(booking.getId());
        if (splitOpt.isEmpty()) {
            return List.of();
        }
        PaymentSplit split = splitOpt.get();
        if (split.getSplitStatus() != SplitStatus.ALLOCATED && split.getSplitStatus() != SplitStatus.SCHEDULED) {
            return List.of();
        }
        BigDecimal totalGross = booking.getFinalAmount() != null && booking.getFinalAmount().compareTo(BigDecimal.ZERO) > 0
                ? booking.getFinalAmount()
                : split.getOwnerAmount().add(split.getPlatformAmount());
        if (totalGross.compareTo(BigDecimal.ZERO) <= 0) {
            return List.of();
        }

        BigDecimal vendorShareToReverse;
        if (refundAmount.compareTo(totalGross) >= 0) {
            vendorShareToReverse = split.getOwnerAmount();
        } else {
            BigDecimal ratio = refundAmount.divide(totalGross, 6, RoundingMode.HALF_UP);
            vendorShareToReverse = split.getOwnerAmount().multiply(ratio).setScale(2, RoundingMode.HALF_UP)
                    .min(split.getOwnerAmount());
        }
        if (vendorShareToReverse.compareTo(BigDecimal.ZERO) <= 0) {
            return List.of();
        }
        return List.of(new CashfreeApiClient.SplitInstruction(
                split.getVendor().getProviderVendorId(),
                vendorShareToReverse));
    }

    @Transactional
    public String markSplitAdjustedOnRefund(Booking booking, BigDecimal refundAmount, String refundReference) {
        Optional<PaymentSplit> splitOpt = paymentSplitRepository.findFirstByBookingIdOrderByCreatedAtDesc(booking.getId());
        if (splitOpt.isEmpty()) {
            return "NO_SPLIT_RECORD";
        }
        PaymentSplit split = splitOpt.get();
        BigDecimal gross = booking.getFinalAmount() != null ? booking.getFinalAmount() : BigDecimal.ZERO;
        boolean fullRefund = gross.compareTo(BigDecimal.ZERO) > 0 && refundAmount.compareTo(gross) >= 0;
        split.setSplitStatus(fullRefund ? SplitStatus.REVERSED : SplitStatus.ADJUSTED);
        split.setProviderReference(refundReference != null ? refundReference : split.getProviderReference());
        paymentSplitRepository.save(split);
        return split.getSplitStatus().name();
    }
}
