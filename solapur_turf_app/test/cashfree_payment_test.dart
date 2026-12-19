import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solapur_turf_app/core/constants/app_constants.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_commission_payments_screen.dart';
import 'package:solapur_turf_app/features/booking/data/models/booking_model.dart';
import 'package:solapur_turf_app/features/payment/data/repositories/cashfree_payment_repository.dart';
import 'package:solapur_turf_app/features/payment/presentation/providers/cashfree_payment_provider.dart';
import 'package:solapur_turf_app/features/payment/presentation/screens/payment_failure_screen.dart';
import 'package:solapur_turf_app/features/payment/presentation/screens/payment_screen.dart';
import 'package:solapur_turf_app/features/payment/presentation/screens/payment_success_screen.dart';

class _FakeCashfreeRepository implements CashfreePaymentRepository {
  CashfreeVerificationResult verifyResult;

  _FakeCashfreeRepository({
    this.verifyResult = const CashfreeVerificationResult(
      bookingId: 'bk-1',
      orderId: 'cf_ord_test_1',
      cfPaymentId: 'cf_pay_test_1',
      provider: 'CASHFREE',
      paymentStatus: 'SUCCESS',
      bookingStatus: 'CONFIRMED',
      amount: 1000.0,
      currency: 'INR',
      paymentMethod: 'upi',
      bankReference: 'UTR123456',
      splitStatus: 'ALLOCATED',
      commissionAmount: 30.0,
      ownerAmount: 970.0,
      verified: true,
      message: 'Payment verified successfully',
    ),
  });

  @override
  Future<CashfreeOrderData> createOrder({
    String? bookingId,
    String transactionType = 'BOOKING_PAYMENT',
    double? amount,
    String? idempotencyKey,
  }) async {
    return CashfreeOrderData(
      id: 'po-1',
      bookingId: bookingId,
      provider: 'CASHFREE',
      environment: 'SANDBOX',
      orderId: 'cf_ord_test_1',
      paymentSessionId: 'session_test_1',
      amount: 1000.0,
      currency: 'INR',
      paymentStatus: 'PENDING',
      commissionPercentage: 3.0,
      commissionAmount: 30.0,
      ownerAmount: 970.0,
      splitStatus: 'SCHEDULED',
    );
  }

  @override
  Future<CashfreeVerificationResult> verifyPayment({
    required String orderId,
    String? cfPaymentId,
  }) async =>
      verifyResult;

  @override
  Future<CashfreeVerificationResult> getOrderStatus(String orderId) async =>
      verifyResult;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCashfreeSdk extends CashfreePaymentService {
  @override
  Future<void> startCheckout({
    required String orderId,
    required String paymentSessionId,
    String? environment,
    bool preferUpiIntent = true,
    required void Function(String orderId) onGatewayReturned,
    required void Function(String message, String orderId) onGatewayError,
  }) async {
    onGatewayReturned(orderId);
  }
}

void main() {
  test('AppConstants defaults to 3% commission and Cashfree provider', () {
    expect(AppConstants.platformCommissionRate, 0.03);
    expect(AppConstants.paymentProvider, 'CASHFREE');
  });

  test('CreateBookingResponseModel parses Cashfree order and 3% split fields',
      () {
    final model = CreateBookingResponseModel.fromJson({
      'bookingId': 'bk-123',
      'advanceAmount': 1000.0,
      'currency': 'INR',
      'paymentProvider': 'CASHFREE',
      'paymentOrderId': 'cf_ord_123',
      'paymentSessionId': 'session_abc',
      'cashfreeEnvironment': 'SANDBOX',
      'platformCommission': 30.0,
      'ownerShare': 970.0,
    });
    final domain = model.toDomain();

    expect(domain.paymentProvider, 'CASHFREE');
    expect(domain.paymentOrderId, 'cf_ord_123');
    expect(domain.paymentSessionId, 'session_abc');
    expect(domain.platformCommission, 30.0);
    expect(domain.ownerShare, 970.0);
  });

  test('CashfreeCheckoutNotifier verifies against backend before marking success',
      () async {
    final unverifiedRepo = _FakeCashfreeRepository(
      verifyResult: const CashfreeVerificationResult(
        orderId: 'cf_ord_test_1',
        provider: 'CASHFREE',
        paymentStatus: 'FAILED',
        amount: 1000.0,
        currency: 'INR',
        verified: false,
        message: 'Bank declined transaction',
      ),
    );
    final failingNotifier = CashfreeCheckoutNotifier(
      unverifiedRepo,
      _FakeCashfreeSdk(),
    );
    final order = await failingNotifier.prepareOrder(bookingId: 'bk-1');
    expect(order, isNotNull);
    await failingNotifier.launchUpiCheckout(order: order!);
    expect(failingNotifier.state.phase, CashfreeUiPhase.failed);

    final verifiedNotifier = CashfreeCheckoutNotifier(
      _FakeCashfreeRepository(),
      _FakeCashfreeSdk(),
    );
    final verifiedOrder = await verifiedNotifier.prepareOrder(bookingId: 'bk-1');
    await verifiedNotifier.launchUpiCheckout(order: verifiedOrder!);
    expect(verifiedNotifier.state.phase, CashfreeUiPhase.success);
    expect(verifiedNotifier.state.verification?.verified, isTrue);
    expect(verifiedNotifier.state.verification?.commissionAmount, 30.0);
    expect(verifiedNotifier.state.verification?.ownerAmount, 970.0);
  });

  testWidgets('PaymentScreen renders booking amount and supported UPI options',
      (tester) async {
    const args = CashfreePaymentArgs(
      bookingId: 'bk-1',
      turfName: 'Solapur Elite Turf',
      bookingDate: '2026-12-20',
      timeRange: '18:00 - 19:00',
      amount: 1000,
      orderId: 'cf_ord_test_1',
      paymentSessionId: 'session_test_1',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cashfreePaymentRepositoryProvider.overrideWithValue(
            _FakeCashfreeRepository(),
          ),
        ],
        child: const MaterialApp(
          home: PaymentScreen(args: args),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Solapur Elite Turf'), findsOneWidget);
    expect(find.text('Google Pay'), findsOneWidget);
    expect(find.text('PhonePe'), findsOneWidget);
    expect(find.text('Paytm'), findsOneWidget);
    expect(find.text('BHIM UPI'), findsOneWidget);
    expect(find.textContaining('via UPI'), findsOneWidget);
  });

  testWidgets('PaymentSuccessScreen and PaymentFailureScreen render actions',
      (tester) async {
    const args = CashfreePaymentArgs(
      bookingId: 'bk-1',
      turfName: 'Solapur Turf',
      bookingDate: '2026-12-20',
      timeRange: '19:00 - 20:00',
      amount: 1000,
    );
    const verification = CashfreeVerificationResult(
      bookingId: 'bk-1',
      orderId: 'cf_ord_test_1',
      cfPaymentId: 'cf_pay_1',
      provider: 'CASHFREE',
      paymentStatus: 'SUCCESS',
      bookingStatus: 'CONFIRMED',
      amount: 1000,
      currency: 'INR',
      bankReference: 'UTR9988',
      verified: true,
      message: 'Verified',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: PaymentSuccessScreen(
          turfName: 'Solapur Turf',
          bookingDate: '2026-12-20',
          timeRange: '19:00 - 20:00',
          verification: verification,
        ),
      ),
    );
    expect(find.text('Booking Confirmed!'), findsOneWidget);
    expect(find.text('UTR9988'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: PaymentFailureScreen(
          args: args,
          wasCancelled: true,
          errorMessage: 'Cancelled by user',
        ),
      ),
    );
    expect(find.text('Payment Cancelled'), findsOneWidget);
    expect(find.text('Retry UPI Payment'), findsOneWidget);
  });

  testWidgets('AdminCommissionPaymentsScreen shows 3.00% default commission',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminCommissionSettingsProvider.overrideWith(
            (_) async => {
              'globalCommissionPercentage': 3.0,
              'ownerOverrides': [],
            },
          ),
          adminPaymentsOverviewProvider.overrideWith((_) async => []),
          adminVendorsOverviewProvider.overrideWith((_) async => []),
          adminCommissionsListProvider.overrideWith((_) async => []),
        ],
        child: const MaterialApp(
          home: AdminCommissionPaymentsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3.00% default'), findsOneWidget);
  });
}
