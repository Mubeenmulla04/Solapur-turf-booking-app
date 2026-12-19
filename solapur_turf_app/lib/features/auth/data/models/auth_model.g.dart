// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$AuthResponseModelImpl _$$AuthResponseModelImplFromJson(
        Map<String, dynamic> json) =>
    _$AuthResponseModelImpl(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      user: json['user'] == null
          ? null
          : UserModel.fromJson(json['user'] as Map<String, dynamic>),
      needsProfileCompletion: json['needsProfileCompletion'] as bool? ?? false,
      signupToken: json['signupToken'] as String?,
      verifiedChannel: json['verifiedChannel'] as String?,
      verifiedIdentifier: json['verifiedIdentifier'] as String?,
      prefilledName: json['prefilledName'] as String?,
      prefilledEmail: json['prefilledEmail'] as String?,
      message: json['message'] as String?,
    );

Map<String, dynamic> _$$AuthResponseModelImplToJson(
        _$AuthResponseModelImpl instance) =>
    <String, dynamic>{
      'accessToken': instance.accessToken,
      'refreshToken': instance.refreshToken,
      'user': instance.user,
      'needsProfileCompletion': instance.needsProfileCompletion,
      'signupToken': instance.signupToken,
      'verifiedChannel': instance.verifiedChannel,
      'verifiedIdentifier': instance.verifiedIdentifier,
      'prefilledName': instance.prefilledName,
      'prefilledEmail': instance.prefilledEmail,
      'message': instance.message,
    };

_$OtpRequestResponseModelImpl _$$OtpRequestResponseModelImplFromJson(
        Map<String, dynamic> json) =>
    _$OtpRequestResponseModelImpl(
      channel: json['channel'] as String? ?? 'EMAIL',
      maskedTarget: json['maskedTarget'] as String? ?? '',
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 600,
      resendCooldownSeconds:
          (json['resendCooldownSeconds'] as num?)?.toInt() ?? 30,
      message: json['message'] as String? ?? 'Verification code sent',
      devOtpHint: json['devOtpHint'] as String?,
    );

Map<String, dynamic> _$$OtpRequestResponseModelImplToJson(
        _$OtpRequestResponseModelImpl instance) =>
    <String, dynamic>{
      'channel': instance.channel,
      'maskedTarget': instance.maskedTarget,
      'expiresInSeconds': instance.expiresInSeconds,
      'resendCooldownSeconds': instance.resendCooldownSeconds,
      'message': instance.message,
      'devOtpHint': instance.devOtpHint,
    };

_$UserModelImpl _$$UserModelImplFromJson(Map<String, dynamic> json) =>
    _$UserModelImpl(
      userId: json['userId'] as String,
      email: json['email'] as String,
      fullName: json['fullName'] as String,
      role: json['role'] as String,
      phone: json['phone'] as String?,
      walletBalance: (json['walletBalance'] as num?)?.toDouble() ?? 0.0,
      loyaltyPoints: (json['loyaltyPoints'] as num?)?.toInt() ?? 0,
      favoriteSports: json['favoriteSports'] as String?,
      preferredTimeSlots: json['preferredTimeSlots'] as String?,
      authProvider: json['authProvider'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );

Map<String, dynamic> _$$UserModelImplToJson(_$UserModelImpl instance) =>
    <String, dynamic>{
      'userId': instance.userId,
      'email': instance.email,
      'fullName': instance.fullName,
      'role': instance.role,
      'phone': instance.phone,
      'walletBalance': instance.walletBalance,
      'loyaltyPoints': instance.loyaltyPoints,
      'favoriteSports': instance.favoriteSports,
      'preferredTimeSlots': instance.preferredTimeSlots,
      'authProvider': instance.authProvider,
      'avatarUrl': instance.avatarUrl,
    };
