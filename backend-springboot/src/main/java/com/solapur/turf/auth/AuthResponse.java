package com.solapur.turf.auth;

import com.solapur.turf.user.UserDto;
import lombok.Builder;
import lombok.Data;

@Data
@Builder
public class AuthResponse {
    private String accessToken;
    private String refreshToken;
    private String tokenType;       // "Bearer"
    private Long   expiresIn;       // seconds until access token expires
    private UserDto user;
    private String message;
}
