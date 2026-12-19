package com.solapur.turf.payment;

import com.solapur.turf.booking.Booking;
import com.solapur.turf.commission.CommissionRecord;
import com.solapur.turf.common.BaseEntity;
import com.solapur.turf.user.User;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "payment_orders")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PaymentOrder extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(columnDefinition = "uuid")
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "booking_id")
    private Booking booking;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Enumerated(EnumType.STRING)
    @Column(name = "transaction_type", nullable = false, length = 64)
    private TransactionType transactionType;

    @Enumerated(EnumType.STRING)
    @Column(name = "provider", nullable = false, length = 32)
    @Builder.Default
    private PaymentGatewayProvider provider = PaymentGatewayProvider.CASHFREE;

    @Column(name = "provider_order_id", nullable = false, unique = true)
    private String providerOrderId;

    @Column(name = "payment_session_id")
    private String paymentSessionId;

    @Column(name = "amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal amount;

    @Column(name = "currency", nullable = false, length = 10)
    @Builder.Default
    private String currency = "INR";

    @Enumerated(EnumType.STRING)
    @Column(name = "payment_status", nullable = false, length = 32)
    @Builder.Default
    private PaymentOrderStatus paymentStatus = PaymentOrderStatus.CREATED;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "commission_record_id")
    private CommissionRecord commissionRecord;

    @Column(name = "idempotency_key", length = 128)
    private String idempotencyKey;
}
