import 'package:freezed_annotation/freezed_annotation.dart';
import '../../domain/entities/user.dart';

part 'auth_model.freezed.dart';
part 'auth_model.g.dart';

@freezed
class AuthResponseModel with _$AuthResponseModel {
  const factory AuthResponseModel({
    @Default('') String accessToken,
    @Default('') String refreshToken,
    UserModel? user,
    @Default(false) bool needsProfileCompletion,
    String? signupToken,
    String? verifiedChannel,
    String? verifiedIdentifier,
    String? prefilledName,
    String? prefilledEmail,
    String? message,
  }) = _AuthResponseModel;

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) =>
      _$AuthResponseModelFromJson(json);
}

@freezed
class OtpRequestResponseModel with _$OtpRequestResponseModel {
  const factory OtpRequestResponseModel({
    @Default('EMAIL') String channel,
    @Default('') String maskedTarget,
    @Default(600) int expiresInSeconds,
    @Default(30) int resendCooldownSeconds,
    @Default('Verification code sent') String message,
    String? devOtpHint,
  }) = _OtpRequestResponseModel;

  factory OtpRequestResponseModel.fromJson(Map<String, dynamic> json) =>
      _$OtpRequestResponseModelFromJson(json);
}

@freezed
class UserModel with _$UserModel {
  const factory UserModel({
    required String userId,
    required String email,
    required String fullName,
    required String role,
    String? phone,
    @Default(0.0) double walletBalance,
    @Default(0) int loyaltyPoints,
    String? favoriteSports,
    String? preferredTimeSlots,
    String? authProvider,
    String? avatarUrl,
  }) = _UserModel;

  factory UserModel.fromJson(Map<String, dynamic> json) =>
      _$UserModelFromJson(json);
}

extension AuthResponseModelX on AuthResponseModel {
  AuthResponse toDomain() => AuthResponse(
        accessToken: accessToken,
        refreshToken: refreshToken,
        user: user?.toDomain(),
        needsProfileCompletion: needsProfileCompletion,
        signupToken: signupToken,
        verifiedChannel: verifiedChannel,
        verifiedIdentifier: verifiedIdentifier,
        prefilledName: prefilledName,
        prefilledEmail: prefilledEmail,
        message: message,
      );
}

extension OtpRequestResponseModelX on OtpRequestResponseModel {
  OtpChallenge toDomain() => OtpChallenge(
        channel: channel,
        maskedTarget: maskedTarget,
        expiresInSeconds: expiresInSeconds,
        resendCooldownSeconds: resendCooldownSeconds,
        message: message,
        devOtpHint: devOtpHint,
      );
}

extension UserModelX on UserModel {
  User toDomain() => User(
        userId: userId,
        email: email,
        fullName: fullName,
        role: UserRoleX.fromString(role),
        phone: phone,
        walletBalance: walletBalance,
        loyaltyPoints: loyaltyPoints,
        favoriteSports: favoriteSports,
        preferredTimeSlots: preferredTimeSlots,
        authProvider: authProvider,
        avatarUrl: avatarUrl,
      );
}
