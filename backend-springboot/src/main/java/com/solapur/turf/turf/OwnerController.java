package com.solapur.turf.turf;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.LinkedHashMap;
import java.util.Map;

@RestController
@RequestMapping("/api/owners")
@RequiredArgsConstructor
public class OwnerController {

    private final OwnerService ownerService;

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getMyProfile(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        Map<String, Object> profile = ownerService.getOwnerProfile(userDetails.getUser());
        return ResponseEntity.ok(ApiResponse.success(profile, "Owner profile retrieved"));
    }

    @PutMapping("/me")
    public ResponseEntity<ApiResponse<Map<String, Object>>> updateMyProfile(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody UpdateOwnerProfileRequest requestData) {
        Map<String, Object> dataMap = new LinkedHashMap<>();
        if (requestData.getBusinessName() != null) dataMap.put("businessName", requestData.getBusinessName());
        if (requestData.getPhone() != null) dataMap.put("contactNumber", requestData.getPhone());
        if (requestData.getAddress() != null) dataMap.put("addressLine1", requestData.getAddress());
        if (requestData.getCity() != null) dataMap.put("city", requestData.getCity());
        if (requestData.getPanNumber() != null) dataMap.put("panNumber", requestData.getPanNumber());
        if (requestData.getGstNumber() != null) dataMap.put("gstNumber", requestData.getGstNumber());
        if (requestData.getBankAccountNumber() != null) dataMap.put("bankAccountNumber", requestData.getBankAccountNumber());
        if (requestData.getIfscCode() != null) dataMap.put("ifscCode", requestData.getIfscCode());
        if (requestData.getBankName() != null) dataMap.put("bankName", requestData.getBankName());
        Map<String, Object> profile = ownerService.updateOwnerProfile(userDetails.getUser(), dataMap);
        return ResponseEntity.ok(ApiResponse.success(profile, "Owner profile updated"));
    }

    @PostMapping("/me/subscription/order")
    public ResponseEntity<ApiResponse<Map<String, Object>>> createSubscriptionOrder(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        Map<String, Object> response = ownerService.createSubscriptionOrder(userDetails.getUser());
        return ResponseEntity.ok(ApiResponse.success(response, "Subscription order created"));
    }

    @PostMapping("/me/renew")
    public ResponseEntity<ApiResponse<Map<String, Object>>> renewSubscription(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestBody(required = false) Map<String, String> body) {
        Map<String, Object> profile = ownerService.renewSubscription(userDetails.getUser(), body);
        return ResponseEntity.ok(ApiResponse.success(profile, "Subscription renewed successfully"));
    }

    @PostMapping("/me/documents")
    public ResponseEntity<ApiResponse<Map<String, Object>>> uploadVerificationDocument(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestParam("file") MultipartFile file,
            @RequestParam("documentType") String documentType) {
        Map<String, Object> profile = ownerService.uploadVerificationDocument(userDetails.getUser(), file, documentType);
        return ResponseEntity.ok(ApiResponse.success(profile, "Verification document uploaded successfully"));
    }
}
