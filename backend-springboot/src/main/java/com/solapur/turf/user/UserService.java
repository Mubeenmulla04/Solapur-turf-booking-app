package com.solapur.turf.user;

import com.solapur.turf.auth.RefreshTokenRepository;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.wallet.UserWallet;
import com.solapur.turf.wallet.UserWalletRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class UserService {

    private static final String STRONG_PASSWORD_REGEX =
            "^(?=.*[a-z])(?=.*[A-Z])(?=.*\\d)(?=.*[^A-Za-z0-9\\s]).{8,128}$";

    private final UserRepository userRepository;
    private final UserWalletRepository userWalletRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final TimeProvider timeProvider;
    private final PasswordEncoder passwordEncoder;
    private final JdbcTemplate jdbcTemplate;

    @Transactional(readOnly = true)
    public UserDto getUserProfile(UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
        return mapToUserDto(user);
    }

    @Transactional
    public UserDto updateUserProfile(UUID userId, UserDto updateDto) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        if (updateDto.getFullName() != null && !updateDto.getFullName().isBlank()) {
            user.setFullName(updateDto.getFullName().trim());
        }
        if (updateDto.getPhone() != null && !updateDto.getPhone().isBlank()) {
            String normalizedPhone = updateDto.getPhone().trim();
            if (!normalizedPhone.equals(user.getPhone()) && userRepository.existsByPhone(normalizedPhone)) {
                throw new ApiException("Phone number already in use", HttpStatus.CONFLICT);
            }
            user.setPhone(normalizedPhone);
        }
        if (updateDto.getFavoriteSports() != null) {
            user.setFavoriteSports(updateDto.getFavoriteSports());
        }
        if (updateDto.getPreferredTimeSlots() != null) {
            user.setPreferredTimeSlots(updateDto.getPreferredTimeSlots());
        }
        if (updateDto.getFcmToken() != null) {
            user.setFcmToken(updateDto.getFcmToken());
        }

        userRepository.save(user);
        return mapToUserDto(user);
    }

    @Transactional
    public UserDto updateUserStatus(UUID userId, boolean isActive) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
        user.setActive(isActive);
        userRepository.save(user);
        return mapToUserDto(user);
    }

    @Transactional
    public void changePassword(UUID userId, String currentPassword, String newPassword) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        if (!passwordEncoder.matches(currentPassword, user.getPasswordHash())) {
            throw new ApiException("Current password is incorrect", HttpStatus.BAD_REQUEST);
        }
        if (newPassword == null || !newPassword.matches(STRONG_PASSWORD_REGEX)) {
            throw new ApiException(
                    "Password must be 8-128 chars with uppercase, lowercase, digit, and special character",
                    HttpStatus.BAD_REQUEST);
        }

        user.setPasswordHash(passwordEncoder.encode(newPassword));
        userRepository.save(user);
        refreshTokenRepository.revokeAllActiveByUserId(userId, timeProvider.nowDateTime());
    }

    @Transactional(readOnly = true)
    public long countUsers() {
        return userRepository.count();
    }

    @Transactional(readOnly = true)
    public Page<UserDto> getAllUsers(Pageable pageable) {
        return mapUserPage(userRepository.findAll(pageable));
    }

    @Transactional(readOnly = true)
    public Page<UserDto> getAllUsers(Pageable pageable, String search, String role) {
        Specification<User> spec = (root, query, cb) -> cb.conjunction();

        if (search != null && !search.trim().isEmpty()) {
            String pattern = "%" + search.trim().toLowerCase() + "%";
            spec = spec.and((root, query, cb) -> cb.or(
                    cb.like(cb.lower(root.get("email")), pattern),
                    cb.like(cb.lower(root.get("fullName")), pattern),
                    cb.like(cb.lower(root.get("phone")), pattern)
            ));
        }

        if (role != null && !role.trim().isEmpty()) {
            try {
                UserRole userRole = UserRole.valueOf(role.trim().toUpperCase());
                spec = spec.and((root, query, cb) -> cb.equal(root.get("role"), userRole));
            } catch (IllegalArgumentException ignored) {
                return Page.empty(pageable);
            }
        }

        return mapUserPage(userRepository.findAll(spec, pageable));
    }

    private Page<UserDto> mapUserPage(Page<User> users) {
        if (users.isEmpty()) {
            return users.map(this::mapToUserDto);
        }
        List<UUID> ids = users.getContent().stream().map(User::getId).toList();
        Map<UUID, BigDecimal> balances = userWalletRepository.findByUserIdIn(ids).stream()
                .collect(Collectors.toMap(w -> w.getUser().getId(), UserWallet::getBalance, (a, b) -> a));
        return users.map(u -> mapToUserDto(u, balances.getOrDefault(u.getId(), BigDecimal.ZERO)));
    }

    @Transactional(readOnly = true)
    public UserDto getUserById(UUID id) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
        return mapToUserDto(user);
    }

    @Transactional
    public UserDto updateUserRole(UUID userId, String newRole) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        if (newRole == null || newRole.trim().isEmpty()) {
            throw new ApiException("Role cannot be null or empty", HttpStatus.BAD_REQUEST);
        }

        try {
            UserRole role = UserRole.valueOf(newRole.trim().toUpperCase());
            user.setRole(role);
            userRepository.save(user);
            return mapToUserDto(user);
        } catch (IllegalArgumentException e) {
            throw new ApiException("Invalid role: " + newRole, HttpStatus.BAD_REQUEST);
        }
    }

    /**
     * Preserves financial and booking audit records!
     * Soft-deactivates the user account when bookings, transactions, refunds, or settlements exist.
     */
    @Transactional
    public void deleteUser(UUID id) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        Integer bookingCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM bookings WHERE user_id = ?", Integer.class, id);
        Integer txCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM transactions WHERE user_id = ?", Integer.class, id);
        Integer refundCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM refunds WHERE user_id = ?", Integer.class, id);

        boolean hasFinancialHistory = (bookingCount != null && bookingCount > 0)
                || (txCount != null && txCount > 0)
                || (refundCount != null && refundCount > 0);

        if (hasFinancialHistory) {
            // Preserve immutable ledger/bookings; deactivate user safely instead of deleting records
            user.setActive(false);
            user.setFcmToken(null);
            userRepository.save(user);
            return;
        }

        // Check owner or team captain / wallet ledger records before hard delete
        Integer ownerCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM turf_owners WHERE user_id = ?", Integer.class, id);
        Integer captainTeamCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM teams WHERE captain_id = ?", Integer.class, id);
        Integer walletTxCount = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM wallet_transactions wt JOIN user_wallets uw ON wt.wallet_id = uw.id WHERE uw.user_id = ?",
                Integer.class, id);
        if ((ownerCount != null && ownerCount > 0)
                || (captainTeamCount != null && captainTeamCount > 0)
                || (walletTxCount != null && walletTxCount > 0)) {
            user.setActive(false);
            user.setFcmToken(null);
            userRepository.save(user);
            return;
        }

        jdbcTemplate.update("DELETE FROM reviews WHERE user_id = ?", id);
        jdbcTemplate.update("DELETE FROM team_members WHERE user_id = ?", id);
        jdbcTemplate.update("DELETE FROM notifications WHERE user_id = ?", id);
        jdbcTemplate.update("DELETE FROM user_wallets WHERE user_id = ?", id);
        userRepository.delete(user);
    }

    @Transactional
    public void updateFcmToken(UUID userId, String fcmToken) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
        user.setFcmToken(fcmToken);
        userRepository.save(user);
    }

    private UserDto mapToUserDto(User user) {
        BigDecimal balance = userWalletRepository.findByUserId(user.getId())
                .map(UserWallet::getBalance)
                .orElse(BigDecimal.ZERO);
        return mapToUserDto(user, balance);
    }

    private UserDto mapToUserDto(User user, BigDecimal balance) {
        return UserDto.builder()
                .userId(user.getId().toString())
                .email(user.getEmail())
                .phone(user.getPhone())
                .fullName(user.getFullName())
                .role(user.getRole())
                .isActive(user.isActive())
                .walletBalance(balance)
                .loyaltyPoints(user.getLoyaltyPoints() != null ? user.getLoyaltyPoints() : 0)
                .favoriteSports(user.getFavoriteSports())
                .preferredTimeSlots(user.getPreferredTimeSlots())
                .fcmToken(user.getFcmToken())
                .build();
    }
}
