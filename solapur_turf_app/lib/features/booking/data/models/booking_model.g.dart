// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'booking_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$BookingModelImpl _$$BookingModelImplFromJson(Map<String, dynamic> json) =>
    _$BookingModelImpl(
      bookingId: json['bookingId'] as String,
      turfId: json['turfId'] as String,
      turfName: json['turfName'] as String?,
      bookingDate: json['bookingDate'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      totalAmount: json['finalAmount'],
      onlineAmount: json['advanceAmount'] ?? 0,
      cashAmount: json['cashAmount'] ?? 0,
      paymentMethod: json['paymentMethod'] as String,
      paymentStatus: json['paymentStatus'] as String,
      bookingStatus: json['bookingStatus'] as String,
      razorpayOrderId: json['razorpayOrderId'] as String?,
      razorpayPaymentId: json['razorpayPaymentId'] as String?,
      couponId: json['couponId'] as String?,
      discountAmount: json['discountAmount'],
      commissionAmount: json['platformCommission'],
      ownerShare: json['ownerShare'],
      refundAmount: json['refundAmount'],
      reservedUntil: json['reservedUntil'] as String?,
      paymentProvider: json['paymentProvider'] as String?,
      paymentOrderId: json['paymentOrderId'] as String?,
      paymentSessionId: json['paymentSessionId'] as String?,
      turf: json['turf'] as Map<String, dynamic>?,
    );

Map<String, dynamic> _$$BookingModelImplToJson(_$BookingModelImpl instance) =>
    <String, dynamic>{
      'bookingId': instance.bookingId,
      'turfId': instance.turfId,
      'turfName': instance.turfName,
      'bookingDate': instance.bookingDate,
      'startTime': instance.startTime,
      'endTime': instance.endTime,
      'finalAmount': instance.totalAmount,
      'advanceAmount': instance.onlineAmount,
      'cashAmount': instance.cashAmount,
      'paymentMethod': instance.paymentMethod,
      'paymentStatus': instance.paymentStatus,
      'bookingStatus': instance.bookingStatus,
      'razorpayOrderId': instance.razorpayOrderId,
      'razorpayPaymentId': instance.razorpayPaymentId,
      'couponId': instance.couponId,
      'discountAmount': instance.discountAmount,
      'platformCommission': instance.commissionAmount,
      'ownerShare': instance.ownerShare,
      'refundAmount': instance.refundAmount,
      'reservedUntil': instance.reservedUntil,
      'paymentProvider': instance.paymentProvider,
      'paymentOrderId': instance.paymentOrderId,
      'paymentSessionId': instance.paymentSessionId,
      'turf': instance.turf,
    };

_$CreateBookingResponseModelImpl _$$CreateBookingResponseModelImplFromJson(
        Map<String, dynamic> json) =>
    _$CreateBookingResponseModelImpl(
      bookingId: json['bookingId'] as String,
      razorpayOrderId: json['razorpayOrderId'] as String?,
      paymentProvider: json['paymentProvider'] as String?,
      paymentOrderId: json['paymentOrderId'] as String?,
      paymentSessionId: json['paymentSessionId'] as String?,
      cashfreeEnvironment: json['cashfreeEnvironment'] as String?,
      platformCommission: json['platformCommission'],
      ownerShare: json['ownerShare'],
      onlineAmount: json['advanceAmount'],
      currency: json['currency'] as String? ?? 'INR',
      reservedUntil: json['reservedUntil'] as String?,
    );

Map<String, dynamic> _$$CreateBookingResponseModelImplToJson(
        _$CreateBookingResponseModelImpl instance) =>
    <String, dynamic>{
      'bookingId': instance.bookingId,
      'razorpayOrderId': instance.razorpayOrderId,
      'paymentProvider': instance.paymentProvider,
      'paymentOrderId': instance.paymentOrderId,
      'paymentSessionId': instance.paymentSessionId,
      'cashfreeEnvironment': instance.cashfreeEnvironment,
      'platformCommission': instance.platformCommission,
      'ownerShare': instance.ownerShare,
      'advanceAmount': instance.onlineAmount,
      'currency': instance.currency,
      'reservedUntil': instance.reservedUntil,
    };
