import 'package:freezed_annotation/freezed_annotation.dart';

part 'user.freezed.dart';

enum UserRole { user, owner, admin }

extension UserRoleX on UserRole {
  String get value => name.toUpperCase();

  static UserRole fromString(String s) => switch (s.toUpperCase()) {
        'OWNER' => UserRole.owner,
        'ADMIN' => UserRole.admin,
        _ => UserRole.user,
      };
}

/// Core user domain entity — no JSON dependency.
@freezed
class User with _$User {
  const factory User({
    required String userId,
    required String email,
    required String fullName,
    required UserRole role,
    String? phone,
    @Default(0.0) double walletBalance,
    @Default(0) int loyaltyPoints,
    String? favoriteSports,
    String? preferredTimeSlots,
    String? authProvider,
    String? avatarUrl,
  }) = _User;
}

/// Holds tokens + user info after successful auth, or signup completion context
/// when a brand-new player verified OTP / Google for the first time.
@freezed
class AuthResponse with _$AuthResponse {
  const factory AuthResponse({
    @Default('') String accessToken,
    @Default('') String refreshToken,
    User? user,
    @Default(false) bool needsProfileCompletion,
    String? signupToken,
    String? verifiedChannel,
    String? verifiedIdentifier,
    String? prefilledName,
    String? prefilledEmail,
    String? message,
  }) = _AuthResponse;
}

@freezed
class OtpChallenge with _$OtpChallenge {
  const factory OtpChallenge({
    required String channel,
    required String maskedTarget,
    required int expiresInSeconds,
    required int resendCooldownSeconds,
    required String message,
    String? devOtpHint,
  }) = _OtpChallenge;
}
