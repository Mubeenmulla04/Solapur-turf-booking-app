import 'package:freezed_annotation/freezed_annotation.dart';
import '../../domain/entities/booking.dart';

part 'booking_model.freezed.dart';
part 'booking_model.g.dart';

@freezed
class BookingModel with _$BookingModel {
  const factory BookingModel({
    required String bookingId,
    required String turfId,
    String? turfName,
    required String bookingDate,
    required String startTime,
    required String endTime,
    @JsonKey(name: 'finalAmount') required dynamic totalAmount,
    @JsonKey(name: 'advanceAmount', defaultValue: 0) required dynamic onlineAmount,
    @JsonKey(defaultValue: 0) dynamic cashAmount,
    required String paymentMethod,
    required String paymentStatus,
    required String bookingStatus,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    String? couponId,
    dynamic discountAmount,
    @JsonKey(name: 'platformCommission') dynamic commissionAmount,
    dynamic ownerShare,
    dynamic refundAmount,
    String? reservedUntil,
    String? paymentProvider,
    String? paymentOrderId,
    String? paymentSessionId,
    Map<String, dynamic>? turf,
  }) = _BookingModel;

  factory BookingModel.fromJson(Map<String, dynamic> json) =>
      _$BookingModelFromJson(json);
}

@freezed
class CreateBookingResponseModel with _$CreateBookingResponseModel {
  const factory CreateBookingResponseModel({
    required String bookingId,
    String? razorpayOrderId,
    String? paymentProvider,
    String? paymentOrderId,
    String? paymentSessionId,
    String? cashfreeEnvironment,
    dynamic platformCommission,
    dynamic ownerShare,
    @JsonKey(name: 'advanceAmount') required dynamic onlineAmount,
    @JsonKey(defaultValue: 'INR') required String currency,
    String? reservedUntil,
  }) = _CreateBookingResponseModel;

  factory CreateBookingResponseModel.fromJson(Map<String, dynamic> json) =>
      _$CreateBookingResponseModelFromJson(json);
}

extension BookingModelX on BookingModel {
  Booking toDomain() => Booking(
        bookingId: bookingId,
        turfId: turfId,
        turfName: (turfName != null && turfName!.isNotEmpty)
            ? turfName!
            : ((turf?['turfName'] as String?) ??
                (turf?['name'] as String?) ??
                (turf?['turf_name'] as String?) ??
                'Turf'),
        bookingDate: bookingDate,
        startTime: startTime,
        endTime: endTime,
        totalAmount: _d(totalAmount),
        onlineAmount: _d(onlineAmount),
        cashAmount: _d(cashAmount),
        paymentMethod: PaymentMethodX.fromString(paymentMethod),
        paymentStatus: PaymentStatusX.fromString(paymentStatus),
        bookingStatus: BookingStatusX.fromString(bookingStatus),
        razorpayOrderId: razorpayOrderId,
        razorpayPaymentId: razorpayPaymentId,
        couponId: couponId,
        discountAmount: discountAmount != null ? _d(discountAmount) : null,
        commissionAmount: commissionAmount != null ? _d(commissionAmount) : null,
        ownerShare: ownerShare != null ? _d(ownerShare) : null,
        refundAmount: refundAmount != null ? _d(refundAmount) : null,
        reservedUntil: reservedUntil,
        paymentProvider: paymentProvider,
        paymentOrderId: paymentOrderId,
        paymentSessionId: paymentSessionId,
      );

  double _d(dynamic v) => double.tryParse(v.toString()) ?? 0;
}

extension CreateBookingResponseModelX on CreateBookingResponseModel {
  CreateBookingResult toDomain() => CreateBookingResult(
        bookingId: bookingId,
        razorpayOrderId: razorpayOrderId ?? '',
        paymentProvider: paymentProvider,
        paymentOrderId: paymentOrderId,
        paymentSessionId: paymentSessionId,
        cashfreeEnvironment: cashfreeEnvironment,
        platformCommission: platformCommission != null
            ? double.tryParse(platformCommission.toString())
            : null,
        ownerShare:
            ownerShare != null ? double.tryParse(ownerShare.toString()) : null,
        onlineAmount: double.tryParse(onlineAmount.toString()) ?? 0,
        currency: currency,
        reservedUntil: reservedUntil,
      );
}
