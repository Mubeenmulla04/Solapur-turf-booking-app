package com.solapur.turf.auth;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class OtpAuthRequest {
    @NotBlank(message = "Email address or mobile number is required")
    private String identifier;
}
