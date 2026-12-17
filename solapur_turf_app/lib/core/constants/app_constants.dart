/// App-wide configuration resolved via `--dart-define` overrides with safe
/// local-development defaults.
class AppConstants {
  AppConstants._();

  static const String _dartDefineApiUrl = String.fromEnvironment('API_BASE_URL');
  static const String _dartDefineRazorpayKey = String.fromEnvironment('RAZORPAY_KEY_ID');
  static const String _dartDefineLogging = String.fromEnvironment('ENABLE_LOGGING');
  static const String _dartDefineCompactLogging =
      String.fromEnvironment('COMPACT_LOGGING');
  static const String _dartDefineConnectTimeout = String.fromEnvironment('CONNECT_TIMEOUT');
  static const String _dartDefineReceiveTimeout = String.fromEnvironment('RECEIVE_TIMEOUT');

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
        : 'http://localhost:8080/api';
    return normalizeApiBaseUrl(raw);
  }

  // ── Network ────────────────────────────────────────────────────────────────
  static Duration get connectTimeout {
    final ms = (int.tryParse(_dartDefineConnectTimeout) ?? 12000).clamp(1000, 120000);
    return Duration(milliseconds: ms);
  }

  static Duration get receiveTimeout {
    final ms = (int.tryParse(_dartDefineReceiveTimeout) ?? 30000).clamp(1000, 120000);
    return Duration(milliseconds: ms);
  }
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
      : 'rzp_test_1DP5mmOlF5G5ag';
  static const String razorpayAppName = 'Solapur Turf Booking';
  static const String razorpayCurrency = 'INR';

  // ── Logging ────────────────────────────────────────────────────────────────
  static bool get enableLogging {
    final raw = _dartDefineLogging.isNotEmpty ? _dartDefineLogging : 'true';
    return raw.toLowerCase() == 'true';
  }

  static bool get compactLogging {
    final raw =
        _dartDefineCompactLogging.isNotEmpty ? _dartDefineCompactLogging : 'true';
    return raw.toLowerCase() == 'true';
  }

  // ── Business Logic ─────────────────────────────────────────────────────────
  static const double platformCommissionRate = 0.10;
  static const double tournamentCommissionPerTeam = 50.0;
  static const int maxTeamMembers = 25;
  static const int teamCodeLength = 8;
  static const int reservationExpiryMinutes = 10;
  static const String defaultCity = 'Solapur';
  static const String defaultLocationLabel = 'Solapur, MH';
  static const List<String> supportedCities = [
    'Solapur',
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
  static const String keyUserEmail = 'user_email';
  static const String keyUserPhone = 'user_phone';
}
