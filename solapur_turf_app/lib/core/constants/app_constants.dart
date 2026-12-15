import 'package:flutter_dotenv/flutter_dotenv.dart';

/// App-wide configuration resolved with --dart-define overrides first,
/// followed by .env defaults for local development.
class AppConstants {
  AppConstants._();

  static const String _dartDefineApiUrl = String.fromEnvironment('API_BASE_URL');
  static const String _dartDefineRazorpayKey = String.fromEnvironment('RAZORPAY_KEY_ID');
  static const String _dartDefineLogging = String.fromEnvironment('ENABLE_LOGGING');

  static String? _env(String key) {
    if (!dotenv.isInitialized) return null;
    final val = dotenv.maybeGet(key);
    return (val != null && val.trim().isNotEmpty) ? val.trim() : null;
  }

  /// Normalizes any base host or /api URL so callers can safely pass either
  /// https://xyz.trycloudflare.com or https://xyz.trycloudflare.com/api.
  static String normalizeApiBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return 'http://localhost:8080/api';
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (!trimmed.endsWith('/api')) {
      trimmed = '$trimmed/api';
    }
    return trimmed;
  }

  // ── Environment ────────────────────────────────────────────────────────────
  static String get apiBaseUrl {
    final raw = _dartDefineApiUrl.isNotEmpty
        ? _dartDefineApiUrl
        : (_env('API_BASE_URL') ?? 'http://localhost:8080/api');
    return normalizeApiBaseUrl(raw);
  }

  // ── Network ────────────────────────────────────────────────────────────────
  static Duration get connectTimeout => Duration(
        milliseconds: int.tryParse(_env('CONNECT_TIMEOUT') ?? '') ?? 30000,
      );
  static Duration get receiveTimeout => Duration(
        milliseconds: int.tryParse(_env('RECEIVE_TIMEOUT') ?? '') ?? 30000,
      );
  static const int maxRetryAttempts = 3;

  // ── API Endpoints ──────────────────────────────────────────────────────────
  static const String endpointLogin = '/auth/login';
  static const String endpointRegister = '/auth/register';
  static const String endpointRefresh = '/auth/refresh';
  static const String endpointMyBookings = '/bookings/my-bookings';
  static const String endpointTurfs = '/turfs';
  static const String endpointHealth = '/health';

  // ── Razorpay Test / Config Key ─────────────────────────────────────────────
  static String get razorpayKeyId => _dartDefineRazorpayKey.isNotEmpty
      ? _dartDefineRazorpayKey
      : (_env('RAZORPAY_KEY_ID') ?? 'rzp_test_1DP5mmOlF5G5ag');
  static const String razorpayAppName = 'Solapur Turf Booking';
  static const String razorpayCurrency = 'INR';

  // ── Logging ────────────────────────────────────────────────────────────────
  static bool get enableLogging {
    final raw = _dartDefineLogging.isNotEmpty
        ? _dartDefineLogging
        : (_env('ENABLE_LOGGING') ?? 'true');
    return raw.toLowerCase() == 'true';
  }

  static bool get compactLogging =>
      (_env('COMPACT_LOGGING') ?? 'true').toLowerCase() == 'true';

  // ── Business Logic ─────────────────────────────────────────────────────────
  static const double platformCommissionRate = 0.10;
  static const double tournamentCommissionPerTeam = 50.0;
  static const int maxTeamMembers = 25;
  static const int teamCodeLength = 8;
  static const int reservationExpiryMinutes = 10;
  static const List<String> supportedCities = [
    'Solapur',
    'Pune',
    'Mumbai',
    'Bangalore',
  ];

  // ── Pagination ─────────────────────────────────────────────────────────────
  static const int defaultPageSize = 10;

  // ── Booking Polling ────────────────────────────────────────────────────────
  static const int bookingPollMaxAttempts = 30;
  static const Duration bookingPollInterval = Duration(seconds: 2);
  static const int paymentVerifyMaxRetries = 3;

  // ── Storage Keys ───────────────────────────────────────────────────────────
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';
  static const String keyUserRole = 'user_role';
  static const String keyUserId = 'user_id';
  static const String keyUserName = 'user_name';
}
