package com.solapur.turf.user;
import com.solapur.turf.auth.UserRole;
import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.Builder;
import lombok.Data;
import java.util.List;

@Data
@Builder
public class UserDto {
    private String userId;
    private String email;
    private String phone;
    private String fullName;
    private UserRole role;
    @JsonProperty("isActive")
    private boolean isActive;
    private String fcmToken;
    private List<String> imageUrls;

    @Builder.Default
    private java.math.BigDecimal walletBalance = java.math.BigDecimal.ZERO;
    @Builder.Default
    private Integer loyaltyPoints = 0;

    private String favoriteSports;
    private String preferredTimeSlots;
    private String authProvider;
    private String avatarUrl;
}
