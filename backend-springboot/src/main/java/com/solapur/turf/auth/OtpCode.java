package com.solapur.turf.auth;

import com.solapur.turf.common.BaseEntity;
import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "otp_codes", indexes = {
        @Index(name = "idx_otp_email", columnList = "email")
})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class OtpCode extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(nullable = false)
    private String email;

    @Column(nullable = false, length = 128)
    private String code;

    @Column(nullable = false)
    private LocalDateTime expiry;

    @Builder.Default
    private boolean isUsed = false;

    @Column(nullable = false)
    @Builder.Default
    private int attempts = 0;

    @Column(nullable = false, length = 32)
    @Builder.Default
    private String purpose = "PASSWORD_RESET";

    @Column(name = "target_channel", nullable = false, length = 16)
    @Builder.Default
    private String targetChannel = "EMAIL";

    public boolean isExpired(LocalDateTime now) {
        return now.isAfter(expiry);
    }

    public boolean isExpired() {
        return LocalDateTime.now().isAfter(expiry);
    }
}
