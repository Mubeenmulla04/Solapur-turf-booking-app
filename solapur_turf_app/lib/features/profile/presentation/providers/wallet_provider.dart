import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/wallet_transaction.dart';
import 'profile_provider.dart';

part 'wallet_provider.g.dart';

@riverpod
Future<List<WalletTransaction>> walletTransactions(Ref ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/wallets/transactions');
    final data = res.data['data'];
    final list = data['content'] as List<dynamic>;
    return list.map((e) => WalletTransaction.fromJson(e as Map<String, dynamic>)).toList();
  } on DioException catch (e) {
    throw Exception('Failed to load wallet transactions: ${e.message}');
  }
}

@riverpod
class WalletTopUp extends _$WalletTopUp {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<Map<String, dynamic>?> createOrder({required double amount}) async {
    state = const AsyncValue.loading();
    final dio = ref.read(apiClientProvider);
    final useCashfree = AppConstants.paymentProvider == 'CASHFREE';
    try {
      final res = await dio.post(
        useCashfree
            ? AppConstants.endpointCashfreeCreateOrder
            : '/payments/create-order',
        data: {
          'amount': amount,
          'currency': 'INR',
          'transactionType': 'WALLET_TOPUP',
        },
      );
      state = const AsyncValue.data(null);
      final body = res.data;
      if (body is Map<String, dynamic>) {
        final inner = body['data'];
        if (inner is Map<String, dynamic>) return inner;
        return body;
      }
      return null;
    } on DioException catch (e) {
      state = AsyncValue.error(e.message ?? 'Order creation failed', StackTrace.current);
      return null;
    }
  }

  Future<void> verifyCashfreePayment({required String orderId}) async {
    state = const AsyncValue.loading();
    final dio = ref.read(apiClientProvider);
    try {
      final res = await dio.post(
        AppConstants.endpointCashfreeVerify,
        data: {'orderId': orderId},
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      if (data?['verified'] != true) {
        final msg = (data?['message'] ?? 'Wallet top-up pending verification').toString();
        state = AsyncValue.error(msg, StackTrace.current);
        return;
      }
      state = const AsyncValue.data(null);
      ref.invalidate(walletTransactionsProvider);
      ref.invalidate(userProfileProvider);
    } on DioException catch (e) {
      final msg = e.response?.data?['message']?.toString() ?? e.message ?? 'Verification failed';
      state = AsyncValue.error(msg, StackTrace.current);
    }
  }

  Future<void> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    state = const AsyncValue.loading();
    final dio = ref.read(apiClientProvider);
    try {
      await dio.post('/payments/verify', data: {
        'razorpayOrderId': orderId,
        'razorpayPaymentId': paymentId,
        'razorpaySignature': signature,
      });
      state = const AsyncValue.data(null);
      ref.invalidate(walletTransactionsProvider);
      ref.invalidate(userProfileProvider);
    } on DioException catch (e) {
      final msg = e.response?.data?['message']?.toString() ?? e.message ?? 'Verification failed';
      state = AsyncValue.error(msg, StackTrace.current);
    }
  }

  Future<bool> withdrawFunds({
    required double amount,
    String? reason,
  }) async {
    state = const AsyncValue.loading();
    final dio = ref.read(apiClientProvider);
    try {
      await dio.post(
        '/wallets/withdraw',
        data: {
          'amount': amount,
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
        options: Options(headers: {
          'Idempotency-Key': 'wdr-${DateTime.now().microsecondsSinceEpoch}',
        }),
      );
      state = const AsyncValue.data(null);
      ref.invalidate(walletTransactionsProvider);
      ref.invalidate(userProfileProvider);
      return true;
    } on DioException catch (e) {
      final msg = e.response?.data?['message']?.toString() ?? e.message ?? 'Withdrawal failed';
      state = AsyncValue.error(msg, StackTrace.current);
      return false;
    }
  }

  Future<void> reportPaymentFailure({
    required String orderId,
    required String paymentId,
    required String errorCode,
    required String errorMessage,
  }) async {
    final dio = ref.read(apiClientProvider);
    try {
      await dio.post('/payments/failure', data: {
        'razorpayOrderId': orderId,
        'razorpayPaymentId': paymentId,
        'errorCode': errorCode,
        'errorDescription': errorMessage,
      });
    } catch (_) {} 
    state = AsyncValue.error(errorMessage, StackTrace.current);
  }
}
