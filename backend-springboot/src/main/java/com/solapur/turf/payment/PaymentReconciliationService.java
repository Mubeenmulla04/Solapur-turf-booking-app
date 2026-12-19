package com.solapur.turf.payment;

import com.solapur.turf.common.TimeProvider;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.List;

/**
 * Periodically reconciles pending Cashfree payment orders against the Cashfree PG API
 * to recover delayed UPI callbacks without relying on client notifications.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class PaymentReconciliationService {

    private final PaymentOrderRepository paymentOrderRepository;
    private final CashfreePaymentService cashfreePaymentService;
    private final TimeProvider timeProvider;

    @Scheduled(fixedDelayString = "${payment.reconciliation.interval-ms:180000}")
    public void reconcilePendingCashfreeOrders() {
        LocalDateTime cutoff = timeProvider.nowDateTime().minusMinutes(2);
        List<PaymentOrder> candidates = paymentOrderRepository
                .findByProviderAndPaymentStatusInAndCreatedAtBefore(
                        PaymentGatewayProvider.CASHFREE,
                        List.of(PaymentOrderStatus.CREATED, PaymentOrderStatus.PENDING),
                        cutoff);

        for (PaymentOrder order : candidates) {
            try {
                cashfreePaymentService.reconcileOrder(order.getProviderOrderId());
            } catch (Exception ex) {
                log.debug("Cashfree reconciliation skipped for order {}: {}",
                        order.getProviderOrderId(), ex.getMessage());
            }
        }
    }
}
