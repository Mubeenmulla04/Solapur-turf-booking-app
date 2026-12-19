package com.solapur.turf.payment;

import com.solapur.turf.booking.Booking;
import com.solapur.turf.common.BaseEntity;
import com.solapur.turf.settlement.VendorAccount;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "payment_splits")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PaymentSplit extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(columnDefinition = "uuid")
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "booking_id", nullable = false)
    private Booking booking;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "payment_order_id")
    private PaymentOrder paymentOrder;

    @Column(name = "provider_order_id", nullable = false)
    private String providerOrderId;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "vendor_id", nullable = false)
    private VendorAccount vendor;

    @Column(name = "owner_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal ownerAmount;

    @Column(name = "platform_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal platformAmount;

    @Enumerated(EnumType.STRING)
    @Column(name = "split_status", nullable = false, length = 32)
    @Builder.Default
    private SplitStatus splitStatus = SplitStatus.PENDING;

    @Column(name = "provider_reference")
    private String providerReference;

    @Column(name = "error_message", columnDefinition = "TEXT")
    private String errorMessage;
}
