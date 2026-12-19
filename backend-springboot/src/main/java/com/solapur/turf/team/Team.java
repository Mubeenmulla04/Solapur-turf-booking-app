package com.solapur.turf.team;

import com.solapur.turf.common.BaseEntity;
import com.solapur.turf.user.User;
import com.solapur.turf.turf.SportType;
import jakarta.persistence.*;
import lombok.*;

import java.security.SecureRandom;
import java.util.Locale;
import java.util.UUID;

@Entity
@Table(name = "teams")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Team extends BaseEntity {

    private static final String INVITE_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
    private static final SecureRandom SECURE_RANDOM = new SecureRandom();

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(nullable = false, unique = true)
    private String name;

    @Column(name = "invite_code", nullable = false, unique = true, length = 8)
    private String inviteCode;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "captain_id", nullable = false)
    private User captain;

    @Enumerated(EnumType.STRING)
    @Column(name = "sport_type", nullable = false)
    private SportType sportType;

    @Column(nullable = false)
    private String city;

    @Column(name = "logo_url")
    private String logoUrl;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private boolean isActive = true;

    @Column(name = "description")
    private String description;

    @PrePersist
    public void generateInviteCode() {
        if (this.inviteCode == null || this.inviteCode.isBlank()) {
            this.inviteCode = generateRandomCode();
        } else {
            this.inviteCode = this.inviteCode.trim().toUpperCase(Locale.ROOT);
        }
    }

    private String generateRandomCode() {
        StringBuilder code = new StringBuilder(8);
        for (int i = 0; i < 8; i++) {
            code.append(INVITE_CHARS.charAt(SECURE_RANDOM.nextInt(INVITE_CHARS.length())));
        }
        return code.toString();
    }
}
