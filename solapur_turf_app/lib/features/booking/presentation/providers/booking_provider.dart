import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/errors/failures.dart';
import '../../data/datasources/booking_remote_datasource.dart';
import '../../data/repositories/booking_repository_impl.dart';
import '../../domain/entities/booking.dart';
import '../../domain/repositories/booking_repository.dart';

part 'booking_provider.freezed.dart';
part 'booking_provider.g.dart';

@riverpod
BookingRepository bookingRepository(Ref ref) => BookingRepositoryImpl(
      BookingRemoteDataSourceImpl(ref.watch(apiClientProvider)),
    );

@freezed
class BookingFlowState with _$BookingFlowState {
  const factory BookingFlowState.idle() = _Idle;
  const factory BookingFlowState.creating() = _Creating;
  const factory BookingFlowState.awaitingPayment(CreateBookingResult result) =
      _AwaitingPayment;
  const factory BookingFlowState.verifying() = _Verifying;
  const factory BookingFlowState.success(Booking booking) = _Success;
  const factory BookingFlowState.error(String message) = _FlowError;
}

@riverpod
class BookingNotifier extends _$BookingNotifier {
  @override
  BookingFlowState build() => const BookingFlowState.idle();

  Future<void> createBooking({
    required String turfId,
    required String bookingDate,
    required String startTime,
    required String endTime,
    String paymentMethod = 'FULL_ONLINE',
    String? idempotencyKey,
  }) async {
    state = const BookingFlowState.creating();
    final result = await ref.read(bookingRepositoryProvider).createBooking(
          turfId: turfId,
          bookingDate: bookingDate,
          startTime: startTime,
          endTime: endTime,
          paymentMethod: paymentMethod,
          idempotencyKey: idempotencyKey,
        );
    result.fold(
      (f) => state = BookingFlowState.error(f.userMessage),
      (data) => state = BookingFlowState.awaitingPayment(data),
    );
  }

  Future<void> verifyPayment({
    required String bookingId,
    required String paymentId,
    required String signature,
    required String orderId,
  }) async {
    state = const BookingFlowState.verifying();
    for (var i = 0; i < 3; i++) {
      final result = await ref.read(bookingRepositoryProvider).verifyPayment(
            bookingId: bookingId,
            paymentId: paymentId,
            signature: signature,
            orderId: orderId,
          );
      if (result.isRight()) {
        final bookingResult =
            await ref.read(bookingRepositoryProvider).getBookingById(bookingId);
        bookingResult.fold(
          (f) => state = BookingFlowState.error(f.userMessage),
          (booking) => state = BookingFlowState.success(booking),
        );
        return;
      }
      if (i == 2) {
        await reconcilePayment(bookingId);
        return;
      }
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  Future<void> reconcilePayment(String bookingId) async {
    state = const BookingFlowState.verifying();
    final result =
        await ref.read(bookingRepositoryProvider).reconcilePayment(bookingId);
    result.fold(
      (f) => state = BookingFlowState.error(f.userMessage),
      (booking) {
        if (booking.paymentStatus == PaymentStatus.paid) {
          state = BookingFlowState.success(booking);
        } else {
          state = const BookingFlowState.error(
            'Payment not captured yet. You can retry checkout within your reservation window.',
          );
        }
      },
    );
  }

  Future<void> reportPaymentFailure({
    required String orderId,
    required String paymentId,
    required String errorCode,
    required String errorMessage,
  }) async {
    await ref.read(bookingRepositoryProvider).reportPaymentFailure(
          orderId: orderId,
          paymentId: paymentId,
          errorCode: errorCode,
          errorMessage: errorMessage,
        );
    state = BookingFlowState.error(errorMessage);
  }

  Future<void> cancelBooking(String bookingId) async {
    final res = await ref.read(bookingRepositoryProvider).cancelBooking(bookingId);
    res.fold(
      (failure) {
        state = BookingFlowState.error(failure.userMessage);
        throw failure;
      },
      (_) {
        state = const BookingFlowState.idle();
      },
    );
  }

  Future<Booking> rescheduleBooking({
    required String bookingId,
    required String newDate,
    required String newStartTime,
    required String newEndTime,
    required String reason,
  }) async {
    final res = await ref.read(bookingRepositoryProvider).rescheduleBooking(
          bookingId: bookingId,
          newDate: newDate,
          newStartTime: newStartTime,
          newEndTime: newEndTime,
          reason: reason,
        );
    return res.fold(
      (failure) {
        state = BookingFlowState.error(failure.userMessage);
        throw failure;
      },
      (booking) {
        state = const BookingFlowState.idle();
        return booking;
      },
    );
  }

  void reset() => state = const BookingFlowState.idle();
}

@riverpod
Future<List<Booking>> myBookings(Ref ref) async {
  final result = await ref.watch(bookingRepositoryProvider).getMyBookings();
  return result.fold((f) => throw f, (data) => data);
}
