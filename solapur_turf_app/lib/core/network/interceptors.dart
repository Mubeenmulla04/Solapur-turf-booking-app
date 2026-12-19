import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';
import '../errors/exceptions.dart';
import 'token_storage.dart';

/// Injects the Bearer token into every outgoing request automatically.
class AuthInterceptor extends Interceptor {
  final TokenStorage _storage;

  AuthInterceptor(this._storage);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Handles 401 Unauthorized responses globally using single-flight refresh token rotation.
class UnauthorizedInterceptor extends Interceptor {
  final Dio _dio;
  final TokenStorage _storage;
  final VoidCallback? onUnauthorized;
  Completer<bool>? _refreshCompleter;

  UnauthorizedInterceptor(
    this._dio,
    this._storage, {
    this.onUnauthorized,
  });

  bool _isAuthRoute(String path) =>
      path.contains('/auth/login') ||
      path.contains('/auth/register') ||
      path.contains('/auth/refresh') ||
      path.contains('/auth/forgot-password');

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final opts = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        _isAuthRoute(opts.path) ||
        opts.extra['_retried_auth'] == true) {
      return handler.next(err);
    }

    final refreshed = await _tryRefreshSession();
    if (!refreshed) {
      await _storage.clearAll();
      onUnauthorized?.call();
      return handler.next(err);
    }

    final newAccessToken = await _storage.getAccessToken();
    if (newAccessToken == null || newAccessToken.isEmpty) {
      await _storage.clearAll();
      onUnauthorized?.call();
      return handler.next(err);
    }

    opts.extra['_retried_auth'] = true;
    opts.headers['Authorization'] = 'Bearer $newAccessToken';
    try {
      final response = await _dio.fetch(opts);
      return handler.resolve(response);
    } on DioException catch (retryErr) {
      if (retryErr.response?.statusCode == 401) {
        await _storage.clearAll();
        onUnauthorized?.call();
      }
      return handler.next(retryErr);
    }
  }

  Future<bool> _tryRefreshSession() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: _dio.options.baseUrl,
          connectTimeout: AppConstants.connectTimeout,
          receiveTimeout: AppConstants.receiveTimeout,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );

      final response = await refreshDio.post(
        AppConstants.endpointRefresh,
        data: {'refreshToken': refreshToken},
      );

      final body = response.data as Map<String, dynamic>?;
      final data = body?['data'] as Map<String, dynamic>?;
      final newAccess = data?['accessToken'] as String?;
      final newRefresh = data?['refreshToken'] as String?;

      if (newAccess == null || newAccess.isEmpty) {
        completer.complete(false);
        return false;
      }

      await _storage.saveTokens(
        accessToken: newAccess,
        refreshToken: (newRefresh != null && newRefresh.isNotEmpty)
            ? newRefresh
            : refreshToken,
      );
      completer.complete(true);
      return true;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }
}

/// Retries transient network errors with exponential backoff (never mutations unless idempotent).
class RetryInterceptor extends Interceptor {
  final Dio _dio;
  final int maxRetries;

  RetryInterceptor(this._dio, {this.maxRetries = AppConstants.maxRetryAttempts});

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final opts = err.requestOptions;
    if (opts.path.contains('/auth/login') || opts.path.contains('/auth/register')) {
      return handler.next(err);
    }
    if (opts.method.toUpperCase() != 'GET' && !opts.headers.containsKey('Idempotency-Key')) {
      return handler.next(err);
    }

    final retryCount = (opts.extra['retry_count'] as int?) ?? 0;

    final isRetryable = err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout;

    if (isRetryable && retryCount < maxRetries) {
      opts.extra['retry_count'] = retryCount + 1;
      await Future.delayed(Duration(seconds: retryCount + 1));
      try {
        final response = await _dio.fetch(opts);
        return handler.resolve(response);
      } catch (_) {
        // Fall through to original error on retry failure
      }
    }
    handler.next(err);
  }
}

/// Converts [DioException] to typed [AppException] subclasses.
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final appException = AppException.fromDioException(err);
    handler.next(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: appException,
        message: appException.message,
      ),
    );
  }
}

/// Short-lived RAM cache strictly for public turf and tournament discovery queries.
/// Booking, slot availability, payment, refund, wallet, and admin endpoints always bypass cache.
class CacheInterceptor extends Interceptor {
  final Map<String, _CacheEntry> _cache = {};
  final Duration maxAge;

  CacheInterceptor({this.maxAge = const Duration(minutes: 2)});

  bool _isCacheablePath(String path) =>
      path == '/turfs' ||
      path.startsWith('/turfs/search') ||
      path == '/tournaments';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final method = options.method.toUpperCase();
    if (method != 'GET' ||
        options.extra['refresh'] == true ||
        !_isCacheablePath(options.path)) {
      return handler.next(options);
    }

    final key = '${options.uri}';
    final entry = _cache[key];
    if (entry != null && DateTime.now().isBefore(entry.expiration)) {
      return handler.resolve(
        Response(
          requestOptions: options,
          data: entry.data,
          statusCode: 200,
          statusMessage: 'OK (Cached)',
        ),
      );
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final method = response.requestOptions.method.toUpperCase();
    final path = response.requestOptions.path;
    if (method == 'GET' && response.statusCode == 200 && _isCacheablePath(path)) {
      _cache['${response.requestOptions.uri}'] = _CacheEntry(
        data: response.data,
        expiration: DateTime.now().add(maxAge),
      );
    } else if (method != 'GET' &&
        response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      _cache.clear();
    }
    handler.next(response);
  }
}

class _CacheEntry {
  final dynamic data;
  final DateTime expiration;

  _CacheEntry({required this.data, required this.expiration});
}
