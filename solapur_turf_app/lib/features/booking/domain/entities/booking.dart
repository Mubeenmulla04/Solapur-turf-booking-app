import 'package:freezed_annotation/freezed_annotation.dart';

part 'booking.freezed.dart';

enum PaymentMethod { fullOnline, partialOnlineCash, cashOnBooking, wallet }
enum PaymentStatus { pending, paid, partiallyPaid, failed, refunded }
enum BookingStatus { pending, confirmed, inProgress, completed, cancelled, expired, noShow }

extension PaymentMethodX on PaymentMethod {
  String get apiValue => switch (this) {
        PaymentMethod.fullOnline => 'FULL_ONLINE',
        PaymentMethod.partialOnlineCash => 'PARTIAL_ONLINE_CASH',
        PaymentMethod.cashOnBooking => 'CASH_ON_BOOKING',
        PaymentMethod.wallet => 'WALLET',
      };

  String get label => switch (this) {
        PaymentMethod.fullOnline => 'Full Online Payment',
        PaymentMethod.partialOnlineCash => '₹50 Advance (Legacy)',
        PaymentMethod.cashOnBooking => 'Cash at Venue (Legacy)',
        PaymentMethod.wallet => 'Wallet (Legacy)',
      };

  static PaymentMethod fromString(String s) => switch (s.toUpperCase()) {
        'PARTIAL_ONLINE_CASH' || 'PARTIAL' => PaymentMethod.partialOnlineCash,
        'CASH_ON_BOOKING' || 'CASH' || 'CASH_AT_VENUE' => PaymentMethod.cashOnBooking,
        'WALLET' => PaymentMethod.wallet,
        _ => PaymentMethod.fullOnline,
      };
}

extension BookingStatusX on BookingStatus {
  String get label => switch (this) {
        BookingStatus.pending => 'Pending',
        BookingStatus.confirmed => 'Confirmed',
        BookingStatus.inProgress => 'In Progress',
        BookingStatus.completed => 'Completed',
        BookingStatus.cancelled => 'Cancelled',
        BookingStatus.expired => 'Expired',
        BookingStatus.noShow => 'No Show',
      };

  static BookingStatus fromString(String s) => switch (s.toUpperCase()) {
        'CONFIRMED' => BookingStatus.confirmed,
        'IN_PROGRESS' => BookingStatus.inProgress,
        'COMPLETED' => BookingStatus.completed,
        'CANCELLED' || 'CANCELLATION_REQUESTED' => BookingStatus.cancelled,
        'EXPIRED' => BookingStatus.expired,
        'NO_SHOW' => BookingStatus.noShow,
        _ => BookingStatus.pending,
      };
}

extension PaymentStatusX on PaymentStatus {
  String get label => switch (this) {
        PaymentStatus.paid => 'Paid',
        PaymentStatus.partiallyPaid => 'Partially Paid',
        PaymentStatus.failed => 'Failed',
        PaymentStatus.refunded => 'Refunded',
        _ => 'Pending',
      };

  static PaymentStatus fromString(String s) => switch (s.toUpperCase()) {
        'PAID' || 'COMPLETED' => PaymentStatus.paid,
        'PARTIALLY_PAID' || 'PARTIAL' => PaymentStatus.partiallyPaid,
        'FAILED' => PaymentStatus.failed,
        'REFUNDED' => PaymentStatus.refunded,
        _ => PaymentStatus.pending,
      };
}

@freezed
class Booking with _$Booking {
  const factory Booking({
    required String bookingId,
    required String turfId,
    required String turfName,
    required String bookingDate,
    required String startTime,
    required String endTime,
    required double totalAmount,
    required double onlineAmount,
    required double cashAmount,
    required PaymentMethod paymentMethod,
    required PaymentStatus paymentStatus,
    required BookingStatus bookingStatus,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    String? couponId,
    double? discountAmount,
    double? commissionAmount,
    double? ownerShare,
    double? refundAmount,
    String? reservedUntil,
    String? paymentProvider,
    String? paymentOrderId,
    String? paymentSessionId,
  }) = _Booking;
}

@freezed
class CreateBookingResult with _$CreateBookingResult {
  const factory CreateBookingResult({
    required String bookingId,
    required String razorpayOrderId,
    String? paymentProvider,
    String? paymentOrderId,
    String? paymentSessionId,
    String? cashfreeEnvironment,
    double? platformCommission,
    double? ownerShare,
    required double onlineAmount,
    required String currency,
    String? reservedUntil,
  }) = _CreateBookingResult;
}
