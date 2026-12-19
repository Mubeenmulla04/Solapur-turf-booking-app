import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:solapur_turf_app/core/network/api_client.dart';
import 'package:solapur_turf_app/core/network/token_storage.dart';
import 'package:solapur_turf_app/core/theme/app_theme.dart';
import 'package:solapur_turf_app/features/auth/data/services/google_auth_service.dart';
import 'package:solapur_turf_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:solapur_turf_app/features/auth/presentation/screens/login_screen.dart';
import 'package:solapur_turf_app/features/auth/presentation/screens/otp_login_screen.dart';
import 'package:solapur_turf_app/features/auth/presentation/screens/register_screen.dart';

class _FakeGoogleAuthService implements GoogleAuthService {
  final String? tokenToReturn;

  _FakeGoogleAuthService(this.tokenToReturn);

  @override
  Future<String?> requestGoogleIdToken() async => tokenToReturn;

  @override
  Future<void> signOut() async {}
}

class _MemoryTokenStorage implements TokenStorage {
  final Map<String, String> _store = {};

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _store['access'] = accessToken;
    _store['refresh'] = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _store['access'];

  @override
  Future<String?> getRefreshToken() async => _store['refresh'];

  @override
  Future<void> saveUserMeta({
    required String userId,
    required String role,
    required String name,
    String? email,
    String? phone,
  }) async {
    _store['userId'] = userId;
    _store['role'] = role;
    _store['name'] = name;
    if (email != null) _store['email'] = email;
    if (phone != null) _store['phone'] = phone;
  }

  @override
  Future<String?> getUserRole() async => _store['role'];

  @override
  Future<String?> getUserId() async => _store['userId'];

  @override
  Future<String?> getUserName() async => _store['name'];

  @override
  Future<String?> getUserEmail() async => _store['email'];

  @override
  Future<String?> getUserPhone() async => _store['phone'];

  @override
  Future<bool> hasValidToken() async => (_store['access'] ?? '').isNotEmpty;

  @override
  Future<void> clearAll() async => _store.clear();
}

class _AuthFlowAdapter implements HttpClientAdapter {
  bool completeCalled = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == '/auth/otp/request') {
      return _json({
        'success': true,
        'message': 'Verification code sent',
        'data': {
          'channel': 'PHONE',
          'maskedTarget': '+91 ******4321',
          'expiresInSeconds': 600,
          'resendCooldownSeconds': 30,
          'message': 'Verification code sent to +91 ******4321',
          'devOtpHint': '654321',
        },
      });
    }
    if (options.path == '/auth/otp/verify') {
      return _json({
        'success': true,
        'message': 'OTP verified',
        'data': {
          'needsProfileCompletion': true,
          'signupToken': 'signed-otp-token',
          'verifiedChannel': 'PHONE',
          'verifiedIdentifier': '9876543210',
        },
      });
    }
    if (options.path == '/auth/google') {
      return _json({
        'success': true,
        'message': 'Google verified',
        'data': {
          'needsProfileCompletion': true,
          'signupToken': 'signed-google-token',
          'verifiedChannel': 'GOOGLE',
          'verifiedIdentifier': 'priya@solapur.com',
          'prefilledName': 'Priya Deshmukh',
          'prefilledEmail': 'priya@solapur.com',
        },
      });
    }
    if (options.path == '/auth/complete-signup') {
      completeCalled = true;
      return _json({
        'success': true,
        'message': 'Welcome',
        'data': {
          'accessToken': 'jwt-access',
          'refreshToken': 'jwt-refresh',
          'needsProfileCompletion': false,
          'user': {
            'userId': 'u-new-1',
            'email': 'rohan@solapur.com',
            'phone': '9876543210',
            'fullName': 'Rohan Shinde',
            'role': 'USER',
          },
        },
      }, statusCode: 201);
    }
    return _json({'success': true, 'data': {}});
  }

  ResponseBody _json(Map<String, dynamic> body, {int statusCode = 200}) {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _UnauthStub extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState.unauthenticated();
}

void main() {
  testWidgets(
    'LoginScreen Quick OTP sends code, verifies on OtpLoginScreen, and completes new-player signup',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final adapter = _AuthFlowAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
        ..httpClientAdapter = adapter;

      final router = GoRouter(
        initialLocation: '/auth/login',
        routes: [
          GoRoute(
            path: '/auth/login',
            builder: (_, __) => const LoginScreen(),
          ),
          GoRoute(
            path: '/auth/otp-login',
            builder: (_, state) =>
                OtpLoginScreen(args: state.extra! as OtpAuthFlowArgs),
          ),
          GoRoute(
            path: '/user/dashboard',
            builder: (_, __) => const Scaffold(body: Text('User Home')),
          ),
        ],
      );

      final storage = _MemoryTokenStorage();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(dio),
            tokenStorageProvider.overrideWithValue(storage),
            authNotifierProvider.overrideWith(_UnauthStub.new),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '9876543210');
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();

      expect(find.byType(OtpLoginScreen), findsOneWidget);
      expect(find.text('Verify & Continue'), findsOneWidget);
      expect(find.text('Local Dev OTP: 654321'), findsOneWidget);

      await tester.tap(find.text('Autofill'));
      await tester.pumpAndSettle();

      // Pinput auto-submits on 6 digits and transitions into 1-step profile completion
      expect(find.text('One last step'), findsOneWidget);
      expect(find.text('Verified • 9876543210'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'Rohan Shinde');
      await tester.enterText(
          find.byType(TextFormField).at(1), 'rohan@solapur.com');
      await tester.ensureVisible(find.text('Finish & Start Playing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finish & Start Playing'));
      await tester.pumpAndSettle();

      expect(adapter.completeCalled, isTrue);
      expect(await storage.getAccessToken(), 'jwt-access');
      expect(find.text('User Home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginScreen Google sign-in opens profile completion for new Google user and RegisterScreen renders social/OTP options cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final adapter = _AuthFlowAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
        ..httpClientAdapter = adapter;

      final router = GoRouter(
        initialLocation: '/auth/login',
        routes: [
          GoRoute(
            path: '/auth/login',
            builder: (_, __) => const LoginScreen(),
          ),
          GoRoute(
            path: '/auth/otp-login',
            builder: (_, state) =>
                OtpLoginScreen(args: state.extra! as OtpAuthFlowArgs),
          ),
          GoRoute(
            path: '/auth/register',
            builder: (_, __) => const RegisterScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(dio),
            tokenStorageProvider.overrideWithValue(_MemoryTokenStorage()),
            authNotifierProvider.overrideWith(_UnauthStub.new),
            googleAuthServiceProvider.overrideWithValue(
              _FakeGoogleAuthService('mock-google-id-token'),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.byType(OtpLoginScreen), findsOneWidget);
      expect(find.text('One last step'), findsOneWidget);
      expect(
        find.text('Google verified • priya@solapur.com'),
        findsOneWidget,
      );

      router.go('/auth/register');
      await tester.pumpAndSettle();
      expect(find.text('Sign up with Google'), findsOneWidget);
      expect(
        find.text('Quick sign up with Mobile / Email OTP'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
