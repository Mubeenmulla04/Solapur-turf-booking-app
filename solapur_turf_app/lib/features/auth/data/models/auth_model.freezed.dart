// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'auth_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

AuthResponseModel _$AuthResponseModelFromJson(Map<String, dynamic> json) {
  return _AuthResponseModel.fromJson(json);
}

/// @nodoc
mixin _$AuthResponseModel {
  String get accessToken => throw _privateConstructorUsedError;
  String get refreshToken => throw _privateConstructorUsedError;
  UserModel? get user => throw _privateConstructorUsedError;
  bool get needsProfileCompletion => throw _privateConstructorUsedError;
  String? get signupToken => throw _privateConstructorUsedError;
  String? get verifiedChannel => throw _privateConstructorUsedError;
  String? get verifiedIdentifier => throw _privateConstructorUsedError;
  String? get prefilledName => throw _privateConstructorUsedError;
  String? get prefilledEmail => throw _privateConstructorUsedError;
  String? get message => throw _privateConstructorUsedError;

  /// Serializes this AuthResponseModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AuthResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AuthResponseModelCopyWith<AuthResponseModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AuthResponseModelCopyWith<$Res> {
  factory $AuthResponseModelCopyWith(
          AuthResponseModel value, $Res Function(AuthResponseModel) then) =
      _$AuthResponseModelCopyWithImpl<$Res, AuthResponseModel>;
  @useResult
  $Res call(
      {String accessToken,
      String refreshToken,
      UserModel? user,
      bool needsProfileCompletion,
      String? signupToken,
      String? verifiedChannel,
      String? verifiedIdentifier,
      String? prefilledName,
      String? prefilledEmail,
      String? message});

  $UserModelCopyWith<$Res>? get user;
}

/// @nodoc
class _$AuthResponseModelCopyWithImpl<$Res, $Val extends AuthResponseModel>
    implements $AuthResponseModelCopyWith<$Res> {
  _$AuthResponseModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AuthResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? accessToken = null,
    Object? refreshToken = null,
    Object? user = freezed,
    Object? needsProfileCompletion = null,
    Object? signupToken = freezed,
    Object? verifiedChannel = freezed,
    Object? verifiedIdentifier = freezed,
    Object? prefilledName = freezed,
    Object? prefilledEmail = freezed,
    Object? message = freezed,
  }) {
    return _then(_value.copyWith(
      accessToken: null == accessToken
          ? _value.accessToken
          : accessToken // ignore: cast_nullable_to_non_nullable
              as String,
      refreshToken: null == refreshToken
          ? _value.refreshToken
          : refreshToken // ignore: cast_nullable_to_non_nullable
              as String,
      user: freezed == user
          ? _value.user
          : user // ignore: cast_nullable_to_non_nullable
              as UserModel?,
      needsProfileCompletion: null == needsProfileCompletion
          ? _value.needsProfileCompletion
          : needsProfileCompletion // ignore: cast_nullable_to_non_nullable
              as bool,
      signupToken: freezed == signupToken
          ? _value.signupToken
          : signupToken // ignore: cast_nullable_to_non_nullable
              as String?,
      verifiedChannel: freezed == verifiedChannel
          ? _value.verifiedChannel
          : verifiedChannel // ignore: cast_nullable_to_non_nullable
              as String?,
      verifiedIdentifier: freezed == verifiedIdentifier
          ? _value.verifiedIdentifier
          : verifiedIdentifier // ignore: cast_nullable_to_non_nullable
              as String?,
      prefilledName: freezed == prefilledName
          ? _value.prefilledName
          : prefilledName // ignore: cast_nullable_to_non_nullable
              as String?,
      prefilledEmail: freezed == prefilledEmail
          ? _value.prefilledEmail
          : prefilledEmail // ignore: cast_nullable_to_non_nullable
              as String?,
      message: freezed == message
          ? _value.message
          : message // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }

  /// Create a copy of AuthResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserModelCopyWith<$Res>? get user {
    if (_value.user == null) {
      return null;
    }

    return $UserModelCopyWith<$Res>(_value.user!, (value) {
      return _then(_value.copyWith(user: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$AuthResponseModelImplCopyWith<$Res>
    implements $AuthResponseModelCopyWith<$Res> {
  factory _$$AuthResponseModelImplCopyWith(_$AuthResponseModelImpl value,
          $Res Function(_$AuthResponseModelImpl) then) =
      __$$AuthResponseModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String accessToken,
      String refreshToken,
      UserModel? user,
      bool needsProfileCompletion,
      String? signupToken,
      String? verifiedChannel,
      String? verifiedIdentifier,
      String? prefilledName,
      String? prefilledEmail,
      String? message});

  @override
  $UserModelCopyWith<$Res>? get user;
}

/// @nodoc
class __$$AuthResponseModelImplCopyWithImpl<$Res>
    extends _$AuthResponseModelCopyWithImpl<$Res, _$AuthResponseModelImpl>
    implements _$$AuthResponseModelImplCopyWith<$Res> {
  __$$AuthResponseModelImplCopyWithImpl(_$AuthResponseModelImpl _value,
      $Res Function(_$AuthResponseModelImpl) _then)
      : super(_value, _then);

  /// Create a copy of AuthResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? accessToken = null,
    Object? refreshToken = null,
    Object? user = freezed,
    Object? needsProfileCompletion = null,
    Object? signupToken = freezed,
    Object? verifiedChannel = freezed,
    Object? verifiedIdentifier = freezed,
    Object? prefilledName = freezed,
    Object? prefilledEmail = freezed,
    Object? message = freezed,
  }) {
    return _then(_$AuthResponseModelImpl(
      accessToken: null == accessToken
          ? _value.accessToken
          : accessToken // ignore: cast_nullable_to_non_nullable
              as String,
      refreshToken: null == refreshToken
          ? _value.refreshToken
          : refreshToken // ignore: cast_nullable_to_non_nullable
              as String,
      user: freezed == user
          ? _value.user
          : user // ignore: cast_nullable_to_non_nullable
              as UserModel?,
      needsProfileCompletion: null == needsProfileCompletion
          ? _value.needsProfileCompletion
          : needsProfileCompletion // ignore: cast_nullable_to_non_nullable
              as bool,
      signupToken: freezed == signupToken
          ? _value.signupToken
          : signupToken // ignore: cast_nullable_to_non_nullable
              as String?,
      verifiedChannel: freezed == verifiedChannel
          ? _value.verifiedChannel
          : verifiedChannel // ignore: cast_nullable_to_non_nullable
              as String?,
      verifiedIdentifier: freezed == verifiedIdentifier
          ? _value.verifiedIdentifier
          : verifiedIdentifier // ignore: cast_nullable_to_non_nullable
              as String?,
      prefilledName: freezed == prefilledName
          ? _value.prefilledName
          : prefilledName // ignore: cast_nullable_to_non_nullable
              as String?,
      prefilledEmail: freezed == prefilledEmail
          ? _value.prefilledEmail
          : prefilledEmail // ignore: cast_nullable_to_non_nullable
              as String?,
      message: freezed == message
          ? _value.message
          : message // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$AuthResponseModelImpl implements _AuthResponseModel {
  const _$AuthResponseModelImpl(
      {this.accessToken = '',
      this.refreshToken = '',
      this.user,
      this.needsProfileCompletion = false,
      this.signupToken,
      this.verifiedChannel,
      this.verifiedIdentifier,
      this.prefilledName,
      this.prefilledEmail,
      this.message});

  factory _$AuthResponseModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$AuthResponseModelImplFromJson(json);

  @override
  @JsonKey()
  final String accessToken;
  @override
  @JsonKey()
  final String refreshToken;
  @override
  final UserModel? user;
  @override
  @JsonKey()
  final bool needsProfileCompletion;
  @override
  final String? signupToken;
  @override
  final String? verifiedChannel;
  @override
  final String? verifiedIdentifier;
  @override
  final String? prefilledName;
  @override
  final String? prefilledEmail;
  @override
  final String? message;

  @override
  String toString() {
    return 'AuthResponseModel(accessToken: $accessToken, refreshToken: $refreshToken, user: $user, needsProfileCompletion: $needsProfileCompletion, signupToken: $signupToken, verifiedChannel: $verifiedChannel, verifiedIdentifier: $verifiedIdentifier, prefilledName: $prefilledName, prefilledEmail: $prefilledEmail, message: $message)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AuthResponseModelImpl &&
            (identical(other.accessToken, accessToken) ||
                other.accessToken == accessToken) &&
            (identical(other.refreshToken, refreshToken) ||
                other.refreshToken == refreshToken) &&
            (identical(other.user, user) || other.user == user) &&
            (identical(other.needsProfileCompletion, needsProfileCompletion) ||
                other.needsProfileCompletion == needsProfileCompletion) &&
            (identical(other.signupToken, signupToken) ||
                other.signupToken == signupToken) &&
            (identical(other.verifiedChannel, verifiedChannel) ||
                other.verifiedChannel == verifiedChannel) &&
            (identical(other.verifiedIdentifier, verifiedIdentifier) ||
                other.verifiedIdentifier == verifiedIdentifier) &&
            (identical(other.prefilledName, prefilledName) ||
                other.prefilledName == prefilledName) &&
            (identical(other.prefilledEmail, prefilledEmail) ||
                other.prefilledEmail == prefilledEmail) &&
            (identical(other.message, message) || other.message == message));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      accessToken,
      refreshToken,
      user,
      needsProfileCompletion,
      signupToken,
      verifiedChannel,
      verifiedIdentifier,
      prefilledName,
      prefilledEmail,
      message);

  /// Create a copy of AuthResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AuthResponseModelImplCopyWith<_$AuthResponseModelImpl> get copyWith =>
      __$$AuthResponseModelImplCopyWithImpl<_$AuthResponseModelImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AuthResponseModelImplToJson(
      this,
    );
  }
}

abstract class _AuthResponseModel implements AuthResponseModel {
  const factory _AuthResponseModel(
      {final String accessToken,
      final String refreshToken,
      final UserModel? user,
      final bool needsProfileCompletion,
      final String? signupToken,
      final String? verifiedChannel,
      final String? verifiedIdentifier,
      final String? prefilledName,
      final String? prefilledEmail,
      final String? message}) = _$AuthResponseModelImpl;

  factory _AuthResponseModel.fromJson(Map<String, dynamic> json) =
      _$AuthResponseModelImpl.fromJson;

  @override
  String get accessToken;
  @override
  String get refreshToken;
  @override
  UserModel? get user;
  @override
  bool get needsProfileCompletion;
  @override
  String? get signupToken;
  @override
  String? get verifiedChannel;
  @override
  String? get verifiedIdentifier;
  @override
  String? get prefilledName;
  @override
  String? get prefilledEmail;
  @override
  String? get message;

  /// Create a copy of AuthResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AuthResponseModelImplCopyWith<_$AuthResponseModelImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

OtpRequestResponseModel _$OtpRequestResponseModelFromJson(
    Map<String, dynamic> json) {
  return _OtpRequestResponseModel.fromJson(json);
}

/// @nodoc
mixin _$OtpRequestResponseModel {
  String get channel => throw _privateConstructorUsedError;
  String get maskedTarget => throw _privateConstructorUsedError;
  int get expiresInSeconds => throw _privateConstructorUsedError;
  int get resendCooldownSeconds => throw _privateConstructorUsedError;
  String get message => throw _privateConstructorUsedError;
  String? get devOtpHint => throw _privateConstructorUsedError;

  /// Serializes this OtpRequestResponseModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of OtpRequestResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $OtpRequestResponseModelCopyWith<OtpRequestResponseModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $OtpRequestResponseModelCopyWith<$Res> {
  factory $OtpRequestResponseModelCopyWith(OtpRequestResponseModel value,
          $Res Function(OtpRequestResponseModel) then) =
      _$OtpRequestResponseModelCopyWithImpl<$Res, OtpRequestResponseModel>;
  @useResult
  $Res call(
      {String channel,
      String maskedTarget,
      int expiresInSeconds,
      int resendCooldownSeconds,
      String message,
      String? devOtpHint});
}

/// @nodoc
class _$OtpRequestResponseModelCopyWithImpl<$Res,
        $Val extends OtpRequestResponseModel>
    implements $OtpRequestResponseModelCopyWith<$Res> {
  _$OtpRequestResponseModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of OtpRequestResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? channel = null,
    Object? maskedTarget = null,
    Object? expiresInSeconds = null,
    Object? resendCooldownSeconds = null,
    Object? message = null,
    Object? devOtpHint = freezed,
  }) {
    return _then(_value.copyWith(
      channel: null == channel
          ? _value.channel
          : channel // ignore: cast_nullable_to_non_nullable
              as String,
      maskedTarget: null == maskedTarget
          ? _value.maskedTarget
          : maskedTarget // ignore: cast_nullable_to_non_nullable
              as String,
      expiresInSeconds: null == expiresInSeconds
          ? _value.expiresInSeconds
          : expiresInSeconds // ignore: cast_nullable_to_non_nullable
              as int,
      resendCooldownSeconds: null == resendCooldownSeconds
          ? _value.resendCooldownSeconds
          : resendCooldownSeconds // ignore: cast_nullable_to_non_nullable
              as int,
      message: null == message
          ? _value.message
          : message // ignore: cast_nullable_to_non_nullable
              as String,
      devOtpHint: freezed == devOtpHint
          ? _value.devOtpHint
          : devOtpHint // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$OtpRequestResponseModelImplCopyWith<$Res>
    implements $OtpRequestResponseModelCopyWith<$Res> {
  factory _$$OtpRequestResponseModelImplCopyWith(
          _$OtpRequestResponseModelImpl value,
          $Res Function(_$OtpRequestResponseModelImpl) then) =
      __$$OtpRequestResponseModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String channel,
      String maskedTarget,
      int expiresInSeconds,
      int resendCooldownSeconds,
      String message,
      String? devOtpHint});
}

/// @nodoc
class __$$OtpRequestResponseModelImplCopyWithImpl<$Res>
    extends _$OtpRequestResponseModelCopyWithImpl<$Res,
        _$OtpRequestResponseModelImpl>
    implements _$$OtpRequestResponseModelImplCopyWith<$Res> {
  __$$OtpRequestResponseModelImplCopyWithImpl(
      _$OtpRequestResponseModelImpl _value,
      $Res Function(_$OtpRequestResponseModelImpl) _then)
      : super(_value, _then);

  /// Create a copy of OtpRequestResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? channel = null,
    Object? maskedTarget = null,
    Object? expiresInSeconds = null,
    Object? resendCooldownSeconds = null,
    Object? message = null,
    Object? devOtpHint = freezed,
  }) {
    return _then(_$OtpRequestResponseModelImpl(
      channel: null == channel
          ? _value.channel
          : channel // ignore: cast_nullable_to_non_nullable
              as String,
      maskedTarget: null == maskedTarget
          ? _value.maskedTarget
          : maskedTarget // ignore: cast_nullable_to_non_nullable
              as String,
      expiresInSeconds: null == expiresInSeconds
          ? _value.expiresInSeconds
          : expiresInSeconds // ignore: cast_nullable_to_non_nullable
              as int,
      resendCooldownSeconds: null == resendCooldownSeconds
          ? _value.resendCooldownSeconds
          : resendCooldownSeconds // ignore: cast_nullable_to_non_nullable
              as int,
      message: null == message
          ? _value.message
          : message // ignore: cast_nullable_to_non_nullable
              as String,
      devOtpHint: freezed == devOtpHint
          ? _value.devOtpHint
          : devOtpHint // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$OtpRequestResponseModelImpl implements _OtpRequestResponseModel {
  const _$OtpRequestResponseModelImpl(
      {this.channel = 'EMAIL',
      this.maskedTarget = '',
      this.expiresInSeconds = 600,
      this.resendCooldownSeconds = 30,
      this.message = 'Verification code sent',
      this.devOtpHint});

  factory _$OtpRequestResponseModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$OtpRequestResponseModelImplFromJson(json);

  @override
  @JsonKey()
  final String channel;
  @override
  @JsonKey()
  final String maskedTarget;
  @override
  @JsonKey()
  final int expiresInSeconds;
  @override
  @JsonKey()
  final int resendCooldownSeconds;
  @override
  @JsonKey()
  final String message;
  @override
  final String? devOtpHint;

  @override
  String toString() {
    return 'OtpRequestResponseModel(channel: $channel, maskedTarget: $maskedTarget, expiresInSeconds: $expiresInSeconds, resendCooldownSeconds: $resendCooldownSeconds, message: $message, devOtpHint: $devOtpHint)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$OtpRequestResponseModelImpl &&
            (identical(other.channel, channel) || other.channel == channel) &&
            (identical(other.maskedTarget, maskedTarget) ||
                other.maskedTarget == maskedTarget) &&
            (identical(other.expiresInSeconds, expiresInSeconds) ||
                other.expiresInSeconds == expiresInSeconds) &&
            (identical(other.resendCooldownSeconds, resendCooldownSeconds) ||
                other.resendCooldownSeconds == resendCooldownSeconds) &&
            (identical(other.message, message) || other.message == message) &&
            (identical(other.devOtpHint, devOtpHint) ||
                other.devOtpHint == devOtpHint));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, channel, maskedTarget,
      expiresInSeconds, resendCooldownSeconds, message, devOtpHint);

  /// Create a copy of OtpRequestResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$OtpRequestResponseModelImplCopyWith<_$OtpRequestResponseModelImpl>
      get copyWith => __$$OtpRequestResponseModelImplCopyWithImpl<
          _$OtpRequestResponseModelImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$OtpRequestResponseModelImplToJson(
      this,
    );
  }
}

abstract class _OtpRequestResponseModel implements OtpRequestResponseModel {
  const factory _OtpRequestResponseModel(
      {final String channel,
      final String maskedTarget,
      final int expiresInSeconds,
      final int resendCooldownSeconds,
      final String message,
      final String? devOtpHint}) = _$OtpRequestResponseModelImpl;

  factory _OtpRequestResponseModel.fromJson(Map<String, dynamic> json) =
      _$OtpRequestResponseModelImpl.fromJson;

  @override
  String get channel;
  @override
  String get maskedTarget;
  @override
  int get expiresInSeconds;
  @override
  int get resendCooldownSeconds;
  @override
  String get message;
  @override
  String? get devOtpHint;

  /// Create a copy of OtpRequestResponseModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$OtpRequestResponseModelImplCopyWith<_$OtpRequestResponseModelImpl>
      get copyWith => throw _privateConstructorUsedError;
}

UserModel _$UserModelFromJson(Map<String, dynamic> json) {
  return _UserModel.fromJson(json);
}

/// @nodoc
mixin _$UserModel {
  String get userId => throw _privateConstructorUsedError;
  String get email => throw _privateConstructorUsedError;
  String get fullName => throw _privateConstructorUsedError;
  String get role => throw _privateConstructorUsedError;
  String? get phone => throw _privateConstructorUsedError;
  double get walletBalance => throw _privateConstructorUsedError;
  int get loyaltyPoints => throw _privateConstructorUsedError;
  String? get favoriteSports => throw _privateConstructorUsedError;
  String? get preferredTimeSlots => throw _privateConstructorUsedError;
  String? get authProvider => throw _privateConstructorUsedError;
  String? get avatarUrl => throw _privateConstructorUsedError;

  /// Serializes this UserModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserModelCopyWith<UserModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserModelCopyWith<$Res> {
  factory $UserModelCopyWith(UserModel value, $Res Function(UserModel) then) =
      _$UserModelCopyWithImpl<$Res, UserModel>;
  @useResult
  $Res call(
      {String userId,
      String email,
      String fullName,
      String role,
      String? phone,
      double walletBalance,
      int loyaltyPoints,
      String? favoriteSports,
      String? preferredTimeSlots,
      String? authProvider,
      String? avatarUrl});
}

/// @nodoc
class _$UserModelCopyWithImpl<$Res, $Val extends UserModel>
    implements $UserModelCopyWith<$Res> {
  _$UserModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? userId = null,
    Object? email = null,
    Object? fullName = null,
    Object? role = null,
    Object? phone = freezed,
    Object? walletBalance = null,
    Object? loyaltyPoints = null,
    Object? favoriteSports = freezed,
    Object? preferredTimeSlots = freezed,
    Object? authProvider = freezed,
    Object? avatarUrl = freezed,
  }) {
    return _then(_value.copyWith(
      userId: null == userId
          ? _value.userId
          : userId // ignore: cast_nullable_to_non_nullable
              as String,
      email: null == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String,
      fullName: null == fullName
          ? _value.fullName
          : fullName // ignore: cast_nullable_to_non_nullable
              as String,
      role: null == role
          ? _value.role
          : role // ignore: cast_nullable_to_non_nullable
              as String,
      phone: freezed == phone
          ? _value.phone
          : phone // ignore: cast_nullable_to_non_nullable
              as String?,
      walletBalance: null == walletBalance
          ? _value.walletBalance
          : walletBalance // ignore: cast_nullable_to_non_nullable
              as double,
      loyaltyPoints: null == loyaltyPoints
          ? _value.loyaltyPoints
          : loyaltyPoints // ignore: cast_nullable_to_non_nullable
              as int,
      favoriteSports: freezed == favoriteSports
          ? _value.favoriteSports
          : favoriteSports // ignore: cast_nullable_to_non_nullable
              as String?,
      preferredTimeSlots: freezed == preferredTimeSlots
          ? _value.preferredTimeSlots
          : preferredTimeSlots // ignore: cast_nullable_to_non_nullable
              as String?,
      authProvider: freezed == authProvider
          ? _value.authProvider
          : authProvider // ignore: cast_nullable_to_non_nullable
              as String?,
      avatarUrl: freezed == avatarUrl
          ? _value.avatarUrl
          : avatarUrl // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$UserModelImplCopyWith<$Res>
    implements $UserModelCopyWith<$Res> {
  factory _$$UserModelImplCopyWith(
          _$UserModelImpl value, $Res Function(_$UserModelImpl) then) =
      __$$UserModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String userId,
      String email,
      String fullName,
      String role,
      String? phone,
      double walletBalance,
      int loyaltyPoints,
      String? favoriteSports,
      String? preferredTimeSlots,
      String? authProvider,
      String? avatarUrl});
}

/// @nodoc
class __$$UserModelImplCopyWithImpl<$Res>
    extends _$UserModelCopyWithImpl<$Res, _$UserModelImpl>
    implements _$$UserModelImplCopyWith<$Res> {
  __$$UserModelImplCopyWithImpl(
      _$UserModelImpl _value, $Res Function(_$UserModelImpl) _then)
      : super(_value, _then);

  /// Create a copy of UserModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? userId = null,
    Object? email = null,
    Object? fullName = null,
    Object? role = null,
    Object? phone = freezed,
    Object? walletBalance = null,
    Object? loyaltyPoints = null,
    Object? favoriteSports = freezed,
    Object? preferredTimeSlots = freezed,
    Object? authProvider = freezed,
    Object? avatarUrl = freezed,
  }) {
    return _then(_$UserModelImpl(
      userId: null == userId
          ? _value.userId
          : userId // ignore: cast_nullable_to_non_nullable
              as String,
      email: null == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String,
      fullName: null == fullName
          ? _value.fullName
          : fullName // ignore: cast_nullable_to_non_nullable
              as String,
      role: null == role
          ? _value.role
          : role // ignore: cast_nullable_to_non_nullable
              as String,
      phone: freezed == phone
          ? _value.phone
          : phone // ignore: cast_nullable_to_non_nullable
              as String?,
      walletBalance: null == walletBalance
          ? _value.walletBalance
          : walletBalance // ignore: cast_nullable_to_non_nullable
              as double,
      loyaltyPoints: null == loyaltyPoints
          ? _value.loyaltyPoints
          : loyaltyPoints // ignore: cast_nullable_to_non_nullable
              as int,
      favoriteSports: freezed == favoriteSports
          ? _value.favoriteSports
          : favoriteSports // ignore: cast_nullable_to_non_nullable
              as String?,
      preferredTimeSlots: freezed == preferredTimeSlots
          ? _value.preferredTimeSlots
          : preferredTimeSlots // ignore: cast_nullable_to_non_nullable
              as String?,
      authProvider: freezed == authProvider
          ? _value.authProvider
          : authProvider // ignore: cast_nullable_to_non_nullable
              as String?,
      avatarUrl: freezed == avatarUrl
          ? _value.avatarUrl
          : avatarUrl // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$UserModelImpl implements _UserModel {
  const _$UserModelImpl(
      {required this.userId,
      required this.email,
      required this.fullName,
      required this.role,
      this.phone,
      this.walletBalance = 0.0,
      this.loyaltyPoints = 0,
      this.favoriteSports,
      this.preferredTimeSlots,
      this.authProvider,
      this.avatarUrl});

  factory _$UserModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserModelImplFromJson(json);

  @override
  final String userId;
  @override
  final String email;
  @override
  final String fullName;
  @override
  final String role;
  @override
  final String? phone;
  @override
  @JsonKey()
  final double walletBalance;
  @override
  @JsonKey()
  final int loyaltyPoints;
  @override
  final String? favoriteSports;
  @override
  final String? preferredTimeSlots;
  @override
  final String? authProvider;
  @override
  final String? avatarUrl;

  @override
  String toString() {
    return 'UserModel(userId: $userId, email: $email, fullName: $fullName, role: $role, phone: $phone, walletBalance: $walletBalance, loyaltyPoints: $loyaltyPoints, favoriteSports: $favoriteSports, preferredTimeSlots: $preferredTimeSlots, authProvider: $authProvider, avatarUrl: $avatarUrl)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserModelImpl &&
            (identical(other.userId, userId) || other.userId == userId) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.fullName, fullName) ||
                other.fullName == fullName) &&
            (identical(other.role, role) || other.role == role) &&
            (identical(other.phone, phone) || other.phone == phone) &&
            (identical(other.walletBalance, walletBalance) ||
                other.walletBalance == walletBalance) &&
            (identical(other.loyaltyPoints, loyaltyPoints) ||
                other.loyaltyPoints == loyaltyPoints) &&
            (identical(other.favoriteSports, favoriteSports) ||
                other.favoriteSports == favoriteSports) &&
            (identical(other.preferredTimeSlots, preferredTimeSlots) ||
                other.preferredTimeSlots == preferredTimeSlots) &&
            (identical(other.authProvider, authProvider) ||
                other.authProvider == authProvider) &&
            (identical(other.avatarUrl, avatarUrl) ||
                other.avatarUrl == avatarUrl));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      userId,
      email,
      fullName,
      role,
      phone,
      walletBalance,
      loyaltyPoints,
      favoriteSports,
      preferredTimeSlots,
      authProvider,
      avatarUrl);

  /// Create a copy of UserModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserModelImplCopyWith<_$UserModelImpl> get copyWith =>
      __$$UserModelImplCopyWithImpl<_$UserModelImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$UserModelImplToJson(
      this,
    );
  }
}

abstract class _UserModel implements UserModel {
  const factory _UserModel(
      {required final String userId,
      required final String email,
      required final String fullName,
      required final String role,
      final String? phone,
      final double walletBalance,
      final int loyaltyPoints,
      final String? favoriteSports,
      final String? preferredTimeSlots,
      final String? authProvider,
      final String? avatarUrl}) = _$UserModelImpl;

  factory _UserModel.fromJson(Map<String, dynamic> json) =
      _$UserModelImpl.fromJson;

  @override
  String get userId;
  @override
  String get email;
  @override
  String get fullName;
  @override
  String get role;
  @override
  String? get phone;
  @override
  double get walletBalance;
  @override
  int get loyaltyPoints;
  @override
  String? get favoriteSports;
  @override
  String? get preferredTimeSlots;
  @override
  String? get authProvider;
  @override
  String? get avatarUrl;

  /// Create a copy of UserModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserModelImplCopyWith<_$UserModelImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
