import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../constants/app_constants.dart';
import 'interceptors.dart';
import 'token_storage.dart';

part 'api_client.g.dart';

/// Callback wired by AuthNotifier so any non-recoverable 401 clears router auth state.
final sessionExpiredHandlerProvider = StateProvider<VoidCallback?>((ref) => null);

@riverpod
Dio apiClient(ApiClientRef ref) {
  final storage = ref.watch(tokenStorageProvider);
  return _buildDio(
    storage,
    onUnauthorized: () => ref.read(sessionExpiredHandlerProvider)?.call(),
  );
}

Dio _buildDio(
  TokenStorage storage, {
  VoidCallback? onUnauthorized,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: AppConstants.connectTimeout,
      receiveTimeout: AppConstants.receiveTimeout,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.addAll([
    AuthInterceptor(storage),
    UnauthorizedInterceptor(dio, storage, onUnauthorized: onUnauthorized),
    CacheInterceptor(),
    RetryInterceptor(dio),
    ErrorInterceptor(),
    if (kDebugMode && AppConstants.enableLogging)
      PrettyDioLogger(
        requestHeader: false,
        requestBody: false,
        responseBody: false,
        error: true,
        compact: AppConstants.compactLogging,
      ),
  ]);

  return dio;
}
