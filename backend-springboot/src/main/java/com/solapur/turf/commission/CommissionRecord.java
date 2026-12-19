package com.solapur.turf.commission;

import com.solapur.turf.booking.Booking;
import com.solapur.turf.common.BaseEntity;
import com.solapur.turf.turf.TurfOwner;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "commission_records")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CommissionRecord extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(columnDefinition = "uuid")
    private UUID id;

    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "booking_id", nullable = false, unique = true)
    private Booking booking;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "owner_id", nullable = false)
    private TurfOwner owner;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "commission_setting_id")
    private CommissionSetting commissionSetting;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "owner_commission_setting_id")
    private OwnerCommissionSetting ownerCommissionSetting;

    @Column(name = "commission_percentage", nullable = false, precision = 5, scale = 2)
    private BigDecimal commissionPercentage;

    @Column(name = "commission_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal commissionAmount;

    @Column(name = "owner_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal ownerAmount;

    @Column(name = "total_amount", nullable = false, precision = 10, scale = 2)
    private BigDecimal totalAmount;

    @Column(name = "currency", nullable = false, length = 10)
    @Builder.Default
    private String currency = "INR";

    @Column(name = "calculated_at", nullable = false)
    private LocalDateTime calculatedAt;
}
