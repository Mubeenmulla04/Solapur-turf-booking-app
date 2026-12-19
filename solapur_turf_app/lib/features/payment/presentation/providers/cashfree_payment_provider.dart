import 'package:flutter/foundation.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfupi.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfupipayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfupi/cfupiutils.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../data/repositories/cashfree_payment_repository.dart';

/// Thin wrapper over `flutter_cashfree_pg_sdk` enforcing duplicate-launch protection
/// and server-side verification callbacks.
class CashfreePaymentService {
  final CFPaymentGatewayService _gateway = CFPaymentGatewayService();
  bool _checkoutInFlight = false;

  Future<void> startCheckout({
    required String orderId,
    required String paymentSessionId,
    String? environment,
    bool preferUpiIntent = true,
    required void Function(String orderId) onGatewayReturned,
    required void Function(String message, String orderId) onGatewayError,
  }) async {
    if (_checkoutInFlight) return;
    _checkoutInFlight = true;

    try {
      final envStr =
          (environment ?? AppConstants.cashfreeEnvironment).toUpperCase();
      final cfEnv = envStr == 'PRODUCTION' || envStr == 'PROD'
          ? CFEnvironment.PRODUCTION
          : CFEnvironment.SANDBOX;

      final session = CFSessionBuilder()
          .setEnvironment(cfEnv)
          .setOrderId(orderId)
          .setPaymentSessionId(paymentSessionId)
          .build();

      _gateway.setCallback(
        (String returnedOrderId) {
          _checkoutInFlight = false;
          onGatewayReturned(
              returnedOrderId.isNotEmpty ? returnedOrderId : orderId);
        },
        (CFErrorResponse errorResponse, String returnedOrderId) {
          _checkoutInFlight = false;
          final msg = errorResponse.getMessage() ?? 'Payment cancelled or failed';
          onGatewayError(
              msg, returnedOrderId.isNotEmpty ? returnedOrderId : orderId);
        },
      );

      var launchedUpiIntent = false;
      if (preferUpiIntent && !kIsWeb) {
        try {
          final apps = await CFUPIUtils().getUPIApps();
          if (apps != null && apps.isNotEmpty) {
            final upi = CFUPIBuilder()
                .setChannel(CFUPIChannel.INTENT_WITH_UI)
                .build();
            final upiPayment = CFUPIPaymentBuilder()
                .setSession(session)
                .setUPI(upi)
                .build();
            _gateway.doPayment(upiPayment);
            launchedUpiIntent = true;
          }
        } catch (_) {
          // Fall back cleanly to Cashfree Web Checkout if UPI app discovery fails.
        }
      }

      if (!launchedUpiIntent) {
        final theme = CFThemeBuilder()
            .setNavigationBarBackgroundColorColor('#0E7C61')
            .setNavigationBarTextColor('#FFFFFF')
            .setButtonBackgroundColor('#0E7C61')
            .setButtonTextColor('#FFFFFF')
            .build();

        final webCheckout = CFWebCheckoutPaymentBuilder()
            .setSession(session)
            .setTheme(theme)
            .build();
        _gateway.doPayment(webCheckout);
      }
    } on CFException catch (e) {
      _checkoutInFlight = false;
      onGatewayError(e.message, orderId);
    } catch (e) {
      _checkoutInFlight = false;
      onGatewayError(e.toString(), orderId);
    }
  }

  void resetLock() {
    _checkoutInFlight = false;
  }
}

final cashfreePaymentServiceProvider = Provider<CashfreePaymentService>(
  (_) => CashfreePaymentService(),
);

enum CashfreeUiPhase {
  idle,
  creatingOrder,
  awaitingUpiCheckout,
  verifyingBackend,
  success,
  failed,
  cancelled,
}

class CashfreePaymentUiState {
  final CashfreeUiPhase phase;
  final CashfreeOrderData? order;
  final CashfreeVerificationResult? verification;
  final String? errorMessage;

  const CashfreePaymentUiState({
    this.phase = CashfreeUiPhase.idle,
    this.order,
    this.verification,
    this.errorMessage,
  });

  CashfreePaymentUiState copyWith({
    CashfreeUiPhase? phase,
    CashfreeOrderData? order,
    CashfreeVerificationResult? verification,
    String? errorMessage,
  }) {
    return CashfreePaymentUiState(
      phase: phase ?? this.phase,
      order: order ?? this.order,
      verification: verification ?? this.verification,
      errorMessage: errorMessage,
    );
  }
}

final cashfreeCheckoutProvider = StateNotifierProvider.autoDispose<
    CashfreeCheckoutNotifier, CashfreePaymentUiState>(
  (ref) => CashfreeCheckoutNotifier(
    ref.watch(cashfreePaymentRepositoryProvider),
    ref.watch(cashfreePaymentServiceProvider),
  ),
);

class CashfreeCheckoutNotifier extends StateNotifier<CashfreePaymentUiState> {
  final CashfreePaymentRepository _repo;
  final CashfreePaymentService _sdk;

  CashfreeCheckoutNotifier(this._repo, this._sdk)
      : super(const CashfreePaymentUiState());

  Future<CashfreeOrderData?> prepareOrder({
    String? bookingId,
    String transactionType = 'BOOKING_PAYMENT',
    double? amount,
    String? idempotencyKey,
  }) async {
    if (state.phase == CashfreeUiPhase.creatingOrder ||
        state.phase == CashfreeUiPhase.verifyingBackend) {
      return state.order;
    }
    state = state.copyWith(
      phase: CashfreeUiPhase.creatingOrder,
      errorMessage: null,
    );
    try {
      final order = await _repo.createOrder(
        bookingId: bookingId,
        transactionType: transactionType,
        amount: amount,
        idempotencyKey: idempotencyKey,
      );
      state = state.copyWith(
        phase: CashfreeUiPhase.awaitingUpiCheckout,
        order: order,
        errorMessage: null,
      );
      return order;
    } catch (e) {
      state = state.copyWith(
        phase: CashfreeUiPhase.failed,
        errorMessage: e.toString(),
      );
      return null;
    }
  }

  Future<void> launchUpiCheckout({
    required CashfreeOrderData order,
    bool preferUpiIntent = true,
  }) async {
    state = state.copyWith(
      phase: CashfreeUiPhase.awaitingUpiCheckout,
      order: order,
      errorMessage: null,
    );
    await _sdk.startCheckout(
      orderId: order.orderId,
      paymentSessionId: order.paymentSessionId,
      environment: order.environment,
      preferUpiIntent: preferUpiIntent,
      onGatewayReturned: (oid) => verifyWithBackend(orderId: oid),
      onGatewayError: (msg, _) {
        final lower = msg.toLowerCase();
        final isCancel =
            lower.contains('cancel') || lower.contains('user_dropped');
        state = state.copyWith(
          phase:
              isCancel ? CashfreeUiPhase.cancelled : CashfreeUiPhase.failed,
          errorMessage: msg,
        );
      },
    );
  }

  /// Never marks payment as confirmed solely on SDK callbacks; verifies against backend API.
  Future<CashfreeVerificationResult?> verifyWithBackend({
    required String orderId,
    int maxAttempts = 3,
  }) async {
    state = state.copyWith(
      phase: CashfreeUiPhase.verifyingBackend,
      errorMessage: null,
    );
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final res = await _repo.verifyPayment(orderId: orderId);
        if (res.verified) {
          state = state.copyWith(
            phase: CashfreeUiPhase.success,
            verification: res,
            errorMessage: null,
          );
          return res;
        }
        if (res.paymentStatus.toUpperCase() == 'FAILED' ||
            res.paymentStatus.toUpperCase() == 'CANCELLED') {
          state = state.copyWith(
            phase: res.paymentStatus.toUpperCase() == 'CANCELLED'
                ? CashfreeUiPhase.cancelled
                : CashfreeUiPhase.failed,
            verification: res,
            errorMessage:
                res.message.isNotEmpty ? res.message : 'Payment was not captured.',
          );
          return res;
        }
        if (attempt == maxAttempts - 1) {
          state = state.copyWith(
            phase: CashfreeUiPhase.failed,
            verification: res,
            errorMessage: res.message.isNotEmpty
                ? res.message
                : 'Payment verification pending. Retry or check booking history.',
          );
          return res;
        }
      } catch (e) {
        if (attempt == maxAttempts - 1) {
          state = state.copyWith(
            phase: CashfreeUiPhase.failed,
            errorMessage: e.toString(),
          );
          return null;
        }
      }
      await Future.delayed(const Duration(seconds: 1));
    }
    return null;
  }

  void reset() {
    _sdk.resetLock();
    state = const CashfreePaymentUiState();
  }
}

final ownerVendorStatusProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref.watch(cashfreePaymentRepositoryProvider).getOwnerVendorStatus();
});

final ownerEarningsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref.watch(cashfreePaymentRepositoryProvider).getOwnerEarnings();
});

final ownerCashfreeSettlementsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(cashfreePaymentRepositoryProvider).getOwnerSettlementRecords();
});

final adminCommissionSettingsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref
      .watch(cashfreePaymentRepositoryProvider)
      .getAdminCommissionSettings();
});

final adminPaymentsOverviewProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(cashfreePaymentRepositoryProvider).getAdminPayments();
});

final adminVendorsOverviewProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(cashfreePaymentRepositoryProvider).getAdminVendors();
});

final adminCommissionsListProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(cashfreePaymentRepositoryProvider).getAdminCommissions();
});
