package com.solapur.turf.config;

import com.solapur.turf.admin.PlatformSettings;
import com.solapur.turf.admin.PlatformSettingsRepository;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.turf.SportType;
import com.solapur.turf.turf.SurfaceType;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.VerificationStatus;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import com.solapur.turf.wallet.UserWallet;
import com.solapur.turf.wallet.UserWalletRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalTime;
import java.util.List;

/**
 * Seeds synthetic demo users (ADMIN, OWNER, USER) and a sample Solapur turf
 * exclusively in dev/local profiles when app.seed-demo-data=true.
 * Never active in prod or test profiles.
 */
@Slf4j
@Component
@Profile({"dev", "local"})
@ConditionalOnProperty(name = "app.seed-demo-data", havingValue = "true")
@RequiredArgsConstructor
public class DevDataInitializer implements ApplicationRunner {

    private final UserRepository userRepository;
    private final UserWalletRepository walletRepository;
    private final TurfOwnerRepository ownerRepository;
    private final TurfListingRepository turfRepository;
    private final PlatformSettingsRepository settingsRepository;
    private final PasswordEncoder passwordEncoder;
    private final TimeProvider timeProvider;

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (settingsRepository.count() == 0) {
            settingsRepository.save(PlatformSettings.builder().build());
        }

        ensureUser("admin@solapur.com", "9000000001", "Demo Admin", "Admin@1234", UserRole.ADMIN);

        User ownerUser = ensureUser("owner@solapur.com", "9000000002", "Demo Turf Owner", "Owner@1234", UserRole.OWNER);
        TurfOwner owner = ownerRepository.findByUserId(ownerUser.getId()).orElseGet(() -> ownerRepository.save(
                TurfOwner.builder()
                        .user(ownerUser)
                        .businessName("Solapur Demo Sports Arena")
                        .contactNumber("9000000002")
                        .addressLine1("Hotgi Road, Solapur")
                        .city("Solapur")
                        .state("Maharashtra")
                        .pinCode("413003")
                        .upiId("demoowner@upi")
                        .verificationStatus(VerificationStatus.APPROVED)
                        .isActive(true)
                        .subscriptionStatus("ACTIVE")
                        .trialStartsAt(timeProvider.nowDateTime())
                        .trialEndsAt(timeProvider.nowDateTime().plusDays(30))
                        .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(365))
                        .build()));

        ensureUser("customer@solapur.com", "9000000003", "Demo Player", "Customer@1234", UserRole.USER);

        if (turfRepository.count() == 0) {
            turfRepository.save(TurfListing.builder()
                    .owner(owner)
                    .name("Solapur Premier Demo Turf")
                    .description("Synthetic FIFA-grade 5v5/7v7 floodlit turf for local & remote demo testing.")
                    .address("Near Siddheshwar Temple, Hotgi Road")
                    .city("Solapur")
                    .state("Maharashtra")
                    .pinCode("413003")
                    .latitude(new BigDecimal("17.6599"))
                    .longitude(new BigDecimal("75.9064"))
                    .sportType(SportType.FOOTBALL)
                    .surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                    .pitchSize("7v7")
                    .isIndoor(false)
                    .hourlyRate(new BigDecimal("1000.00"))
                    .peakHourRate(new BigDecimal("1300.00"))
                    .peakHours(List.of("18:00-22:00"))
                    .amenities(List.of("Parking", "Floodlights", "Drinking Water", "Changing Room"))
                    .openingTime(LocalTime.of(6, 0))
                    .closingTime(LocalTime.of(23, 0))
                    .isActive(true)
                    .isVerified(true)
                    .isFeatured(true)
                    .ratingAverage(new BigDecimal("4.80"))
                    .reviewCount(12)
                    .build());
            log.info("Seeded synthetic Solapur demo turf for dev profile.");
        }
    }

    private User ensureUser(String email, String phone, String fullName, String rawPassword, UserRole role) {
        return userRepository.findByEmail(email).orElseGet(() -> {
            User created = userRepository.save(User.builder()
                    .email(email)
                    .phone(phone)
                    .fullName(fullName)
                    .passwordHash(passwordEncoder.encode(rawPassword))
                    .role(role)
                    .isVerified(true)
                    .isActive(true)
                    .build());
            walletRepository.save(UserWallet.builder().user(created).build());
            log.info("Seeded synthetic dev user [{}] with role {}", email, role);
            return created;
        });
    }
}
