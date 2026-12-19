import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/api_client.dart';

class CashfreeOrderData {
  final String id;
  final String? bookingId;
  final String provider;
  final String environment;
  final String orderId;
  final String paymentSessionId;
  final double amount;
  final String currency;
  final String paymentStatus;
  final double? commissionPercentage;
  final double? commissionAmount;
  final double? ownerAmount;
  final String? splitStatus;

  const CashfreeOrderData({
    required this.id,
    this.bookingId,
    required this.provider,
    required this.environment,
    required this.orderId,
    required this.paymentSessionId,
    required this.amount,
    required this.currency,
    required this.paymentStatus,
    this.commissionPercentage,
    this.commissionAmount,
    this.ownerAmount,
    this.splitStatus,
  });

  factory CashfreeOrderData.fromJson(Map<String, dynamic> json) {
    return CashfreeOrderData(
      id: (json['id'] ?? '').toString(),
      bookingId: json['bookingId']?.toString(),
      provider: (json['provider'] ?? 'CASHFREE').toString(),
      environment: (json['environment'] ?? 'SANDBOX').toString(),
      orderId: (json['orderId'] ?? '').toString(),
      paymentSessionId: (json['paymentSessionId'] ?? '').toString(),
      amount: double.tryParse((json['amount'] ?? 0).toString()) ?? 0,
      currency: (json['currency'] ?? 'INR').toString(),
      paymentStatus: (json['paymentStatus'] ?? 'CREATED').toString(),
      commissionPercentage: json['commissionPercentage'] != null
          ? double.tryParse(json['commissionPercentage'].toString())
          : null,
      commissionAmount: json['commissionAmount'] != null
          ? double.tryParse(json['commissionAmount'].toString())
          : null,
      ownerAmount: json['ownerAmount'] != null
          ? double.tryParse(json['ownerAmount'].toString())
          : null,
      splitStatus: json['splitStatus']?.toString(),
    );
  }
}

class CashfreeVerificationResult {
  final String? bookingId;
  final String orderId;
  final String? cfPaymentId;
  final String provider;
  final String paymentStatus;
  final String? bookingStatus;
  final double amount;
  final String currency;
  final String? paymentMethod;
  final String? bankReference;
  final String? splitStatus;
  final double? commissionAmount;
  final double? ownerAmount;
  final bool verified;
  final String message;

  const CashfreeVerificationResult({
    this.bookingId,
    required this.orderId,
    this.cfPaymentId,
    required this.provider,
    required this.paymentStatus,
    this.bookingStatus,
    required this.amount,
    required this.currency,
    this.paymentMethod,
    this.bankReference,
    this.splitStatus,
    this.commissionAmount,
    this.ownerAmount,
    required this.verified,
    required this.message,
  });

  factory CashfreeVerificationResult.fromJson(Map<String, dynamic> json) {
    return CashfreeVerificationResult(
      bookingId: json['bookingId']?.toString(),
      orderId: (json['orderId'] ?? '').toString(),
      cfPaymentId: json['cfPaymentId']?.toString(),
      provider: (json['provider'] ?? 'CASHFREE').toString(),
      paymentStatus: (json['paymentStatus'] ?? 'PENDING').toString(),
      bookingStatus: json['bookingStatus']?.toString(),
      amount: double.tryParse((json['amount'] ?? 0).toString()) ?? 0,
      currency: (json['currency'] ?? 'INR').toString(),
      paymentMethod: json['paymentMethod']?.toString(),
      bankReference: json['bankReference']?.toString(),
      splitStatus: json['splitStatus']?.toString(),
      commissionAmount: json['commissionAmount'] != null
          ? double.tryParse(json['commissionAmount'].toString())
          : null,
      ownerAmount: json['ownerAmount'] != null
          ? double.tryParse(json['ownerAmount'].toString())
          : null,
      verified: json['verified'] == true,
      message: (json['message'] ?? '').toString(),
    );
  }
}

final cashfreePaymentRepositoryProvider = Provider<CashfreePaymentRepository>(
  (ref) => CashfreePaymentRepository(ref.watch(apiClientProvider)),
);

class CashfreePaymentRepository {
  final Dio _dio;

  CashfreePaymentRepository(this._dio);

  Future<CashfreeOrderData> createOrder({
    String? bookingId,
    String transactionType = 'BOOKING_PAYMENT',
    double? amount,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _dio.post(
        AppConstants.endpointCashfreeCreateOrder,
        data: {
          if (bookingId != null && bookingId.isNotEmpty) 'bookingId': bookingId,
          'transactionType': transactionType,
          if (amount != null && transactionType != 'BOOKING_PAYMENT')
            'amount': amount,
          'currency': 'INR',
        },
        options: idempotencyKey != null && idempotencyKey.isNotEmpty
            ? Options(headers: {'Idempotency-Key': idempotencyKey})
            : null,
      );
      final data = _unwrapMap(response);
      return CashfreeOrderData.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<CashfreeVerificationResult> verifyPayment({
    required String orderId,
    String? cfPaymentId,
  }) async {
    try {
      final response = await _dio.post(
        AppConstants.endpointCashfreeVerify,
        data: {
          'orderId': orderId,
          if (cfPaymentId != null && cfPaymentId.isNotEmpty)
            'cfPaymentId': cfPaymentId,
        },
      );
      return CashfreeVerificationResult.fromJson(_unwrapMap(response));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<CashfreeVerificationResult> getOrderStatus(String orderId) async {
    try {
      final response = await _dio.get(
        '${AppConstants.endpointCashfreeStatus}/$orderId/status',
      );
      return CashfreeVerificationResult.fromJson(_unwrapMap(response));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> onboardOwnerVendor({
    String? accountHolderName,
    String? bankAccountNumber,
    String? ifscCode,
    String? upiVpa,
    String? panNumber,
    String? gstNumber,
  }) async {
    try {
      final response = await _dio.post(
        AppConstants.endpointOwnerCashfreeOnboard,
        data: {
          if (accountHolderName != null && accountHolderName.isNotEmpty)
            'accountHolderName': accountHolderName,
          if (bankAccountNumber != null && bankAccountNumber.isNotEmpty)
            'bankAccountNumber': bankAccountNumber,
          if (ifscCode != null && ifscCode.isNotEmpty) 'ifscCode': ifscCode,
          if (upiVpa != null && upiVpa.isNotEmpty) 'upiVpa': upiVpa,
          if (panNumber != null && panNumber.isNotEmpty) 'panNumber': panNumber,
          if (gstNumber != null && gstNumber.isNotEmpty) 'gstNumber': gstNumber,
        },
      );
      return _unwrapMap(response);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> getOwnerVendorStatus() async {
    try {
      final response = await _dio.get(AppConstants.endpointOwnerCashfreeStatus);
      return _unwrapMap(response);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> getOwnerEarnings() async {
    try {
      final response = await _dio.get(AppConstants.endpointOwnerEarnings);
      return _unwrapMap(response);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> getOwnerSettlementRecords({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        AppConstants.endpointOwnerSettlements,
        queryParameters: {'page': page, 'limit': limit},
      );
      final data = _unwrapMap(response);
      final list = data['content'] as List<dynamic>? ?? [];
      return list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> getAdminCommissionSettings() async {
    try {
      final response =
          await _dio.get(AppConstants.endpointAdminCommissionSettings);
      return _unwrapMap(response);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> updateGlobalCommission({
    required double percentage,
    String? notes,
  }) async {
    try {
      final response = await _dio.put(
        AppConstants.endpointAdminCommissionSettings,
        data: {
          'commissionPercentage': percentage,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );
      return _unwrapMap(response);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> updateOwnerCommission({
    required String ownerId,
    required double percentage,
    String? notes,
  }) async {
    try {
      final response = await _dio.put(
        '/admin/owners/$ownerId/commission-settings',
        data: {
          'commissionPercentage': percentage,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );
      return _unwrapMap(response);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> clearOwnerCommissionOverride(String ownerId) async {
    try {
      await _dio.delete('/admin/owners/$ownerId/commission-settings');
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> getAdminPayments({
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final response = await _dio.get(
        AppConstants.endpointAdminPayments,
        queryParameters: {'page': page, 'limit': limit},
      );
      final data = _unwrapMap(response);
      final list = data['content'] as List<dynamic>? ?? [];
      return list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> getAdminVendors() async {
    try {
      final response = await _dio.get(AppConstants.endpointAdminVendors);
      final body = response.data as Map<String, dynamic>?;
      final list = body?['data'] as List<dynamic>? ?? [];
      return list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> getAdminCommissions({
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final response = await _dio.get(
        AppConstants.endpointAdminCommissions,
        queryParameters: {'page': page, 'limit': limit},
      );
      final data = _unwrapMap(response);
      final list = data['content'] as List<dynamic>? ?? [];
      return list
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Map<String, dynamic> _unwrapMap(Response response) {
    final body = response.data;
    if (body is Map<String, dynamic>) {
      final inner = body['data'];
      if (inner is Map) {
        return Map<String, dynamic>.from(inner);
      }
      return body;
    }
    throw const ServerException('Unexpected response payload from server');
  }
}
