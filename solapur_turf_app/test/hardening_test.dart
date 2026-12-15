import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solapur_turf_app/core/constants/app_constants.dart';
import 'package:solapur_turf_app/core/errors/exceptions.dart';
import 'package:solapur_turf_app/core/network/api_client.dart';
import 'package:solapur_turf_app/core/network/interceptors.dart';
import 'package:solapur_turf_app/core/network/token_storage.dart';
import 'package:solapur_turf_app/features/booking/domain/entities/booking.dart';
import 'package:solapur_turf_app/features/booking/presentation/screens/user_refunds_screen.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_slots_screen.dart';
import 'package:solapur_turf_app/features/turf/domain/entities/turf_listing.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_manage_turfs_screen.dart';

class _InMemoryTokenStorage extends TokenStorage {
  String? access;
  String? refresh;
  bool cleared = false;

  _InMemoryTokenStorage({this.access, this.refresh});

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => access;

  @override
  Future<String?> getRefreshToken() async => refresh;

  @override
  Future<void> clearAll() async {
    access = null;
    refresh = null;
    cleared = true;
  }
}

class _StubHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _StubHttpAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN', null);
  });

  group('AppConstants URL normalization & online-only constants', () {
    test('normalizes bare Cloudflare tunnel HTTPS URL to /api', () {
      expect(
        AppConstants.normalizeApiBaseUrl('https://sample-tunnel.trycloudflare.com'),
        equals('https://sample-tunnel.trycloudflare.com/api'),
      );
      expect(
        AppConstants.normalizeApiBaseUrl('https://sample-tunnel.trycloudflare.com///'),
        equals('https://sample-tunnel.trycloudflare.com/api'),
      );
      expect(
        AppConstants.normalizeApiBaseUrl('http://localhost:8080/api'),
        equals('http://localhost:8080/api'),
      );
    });
  });

  group('Booking enums backward & hardening compatibility', () {
    test('parses EXPIRED and legacy payment methods safely', () {
      expect(BookingStatusX.fromString('EXPIRED'), BookingStatus.expired);
      expect(BookingStatusX.fromString('CONFIRMED'), BookingStatus.confirmed);
      expect(PaymentMethodX.fromString('FULL_ONLINE'), PaymentMethod.fullOnline);
      expect(PaymentMethodX.fromString('PARTIAL_ONLINE_CASH'), PaymentMethod.partialOnlineCash);
      expect(PaymentMethodX.fromString('CASH_ON_BOOKING'), PaymentMethod.cashOnBooking);
      expect(PaymentMethodX.fromString('WALLET'), PaymentMethod.wallet);
    });
  });

  group('CacheInterceptor path filtering', () {
    test('bypasses cache for /slots and /bookings while caching /turfs', () async {
      var hits = 0;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'));
      dio.httpClientAdapter = _StubHttpAdapter((opts) async {
        hits++;
        return ResponseBody.fromString(
          jsonEncode({'hit': hits}),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });
      dio.interceptors.add(CacheInterceptor());

      await dio.get('/turfs');
      await dio.get('/turfs');
      expect(hits, equals(1), reason: 'Second GET /turfs should hit RAM cache');

      await dio.get('/slots/turf-1');
      await dio.get('/slots/turf-1');
      expect(hits, equals(3), reason: 'Slot availability must NEVER be served stale from cache');
    });
  });

  group('UnauthorizedInterceptor logout on missing refresh token', () {
    test('clears tokens and triggers onUnauthorized when refresh unavailable', () async {
      final storage = _InMemoryTokenStorage(access: 'expired-jwt', refresh: null);
      var callbackTriggered = false;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'));
      dio.httpClientAdapter = _StubHttpAdapter((opts) async {
        return ResponseBody.fromString(
          jsonEncode({'success': false, 'message': 'Unauthorized'}),
          401,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });
      dio.interceptors.add(
        UnauthorizedInterceptor(
          dio,
          storage,
          onUnauthorized: () => callbackTriggered = true,
        ),
      );

      await expectLater(
        () => dio.get('/bookings/my-bookings'),
        throwsA(isA<DioException>()),
      );
      expect(storage.cleared, isTrue);
      expect(callbackTriggered, isTrue);
    });
  });

  group('Widget tests for Refund & Owner Slots screens', () {
    testWidgets('UserRefundsScreen displays refunds and gateway ref', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            myRefundsProvider.overrideWith(
              (ref) async => [
                {
                  'turfName': 'Solapur Arena',
                  'bookingReference': 'BK-1234ABCD',
                  'refundMethod': 'ORIGINAL_PAYMENT',
                  'status': 'PROCESSED',
                  'approvedAmount': 1200,
                  'gatewayRefundId': 'rfnd_test_9988',
                }
              ],
            ),
          ],
          child: const MaterialApp(home: UserRefundsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Solapur Arena'), findsOneWidget);
      expect(find.text('PROCESSED'), findsOneWidget);
      expect(find.textContaining('rfnd_test_9988'), findsOneWidget);
    });

    testWidgets('OwnerSlotsScreen renders owner turfs dropdown and slots grid', (tester) async {
      final stubDio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'));
      stubDio.httpClientAdapter = _StubHttpAdapter((_) async {
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'slot-1',
                'turfId': 't-1',
                'date': '2026-12-20',
                'startTime': '07:00',
                'endTime': '08:00',
                'status': 'AVAILABLE',
                'price': 1000,
              }
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(stubDio),
            myTurfsProvider.overrideWith(
              (ref) async => [
                const TurfListing(
                  turfId: 't-1',
                  turfName: 'Green Pitch Solapur',
                  address: 'Hotgi Rd',
                  city: 'Solapur',
                  state: 'Maharashtra',
                  pincode: '413003',
                  sportType: SportType.football,
                  surfaceType: SurfaceType.artificialGrass,
                  hourlyRate: 1000,
                  isActive: true,
                  ratingAverage: 4.8,
                  totalReviews: 12,
                ),
              ],
            ),
          ],
          child: const MaterialApp(home: OwnerSlotsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Slot Calendar & Blocking'), findsOneWidget);
      expect(find.text('Open (Tap to block)'), findsOneWidget);
    });
  });

  group('Network disconnection and timeout resilience', () {
    test('ErrorInterceptor maps connectionError and connectionTimeout to NetworkException', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'));
      dio.interceptors.add(ErrorInterceptor());

      dio.httpClientAdapter = _StubHttpAdapter((opts) async {
        throw DioException.connectionError(
          requestOptions: opts,
          reason: 'SocketException: Failed host lookup',
        );
      });

      await expectLater(
        () => dio.get('/turfs'),
        throwsA(
          isA<DioException>().having(
            (e) => e.error,
            'error',
            isA<NetworkException>().having(
              (n) => n.message,
              'message',
              contains('No internet connection'),
            ),
          ),
        ),
      );

      dio.httpClientAdapter = _StubHttpAdapter((opts) async {
        throw DioException.connectionTimeout(
          requestOptions: opts,
          timeout: const Duration(seconds: 5),
        );
      });

      await expectLater(
        () => dio.get('/turfs'),
        throwsA(
          isA<DioException>().having(
            (e) => e.error,
            'error',
            isA<NetworkException>().having(
              (n) => n.message,
              'message',
              contains('Connection timed out'),
            ),
          ),
        ),
      );
    });
  });
}
