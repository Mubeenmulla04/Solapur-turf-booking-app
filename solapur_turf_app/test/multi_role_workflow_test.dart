import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solapur_turf_app/core/constants/app_constants.dart';
import 'package:solapur_turf_app/core/network/api_client.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_refunds_screen.dart';
import 'package:solapur_turf_app/features/auth/presentation/screens/login_screen.dart';
import 'package:solapur_turf_app/features/booking/presentation/screens/user_refunds_screen.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_manage_turfs_screen.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_slots_screen.dart';
import 'package:solapur_turf_app/features/turf/domain/entities/turf_listing.dart';

class MockWorkflowBackendAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = switch (options.path) {
      '/refunds/my-refunds' => {
          'success': true,
          'data': [
            {
              'turfName': 'Solapur Premier Demo Turf',
              'bookingReference': 'BK-77889900',
              'refundMethod': 'ORIGINAL_PAYMENT',
              'status': 'PROCESSED',
              'approvedAmount': 1000,
              'gatewayRefundId': 'rfnd_test_112233',
            }
          ],
        },
      '/refunds/admin/all' => {
          'success': true,
          'data': [
            {
              'id': 'ref-1',
              'turfName': 'Solapur Premier Demo Turf',
              'bookingReference': 'BK-77889900',
              'refundMethod': 'ORIGINAL_PAYMENT',
              'status': 'PROCESSED',
              'approvedAmount': 1000,
              'gatewayRefundId': 'rfnd_test_112233',
            }
          ],
        },
      '/payments/exceptions' => {
          'success': true,
          'data': [
            {
              'id': 'pex-1',
              'exceptionType': 'LATE_PAYMENT_AFTER_EXPIRY',
              'gatewayPaymentId': 'pay_late_001',
              'status': 'OPEN',
              'amount': 1000,
            }
          ],
        },
      '/owner/slots/all' => {
          'success': true,
          'data': [
            {
              'id': 'slot-1',
              'turfId': 'turf-1',
              'date': '2026-12-20',
              'startTime': '09:00',
              'endTime': '10:00',
              'status': 'AVAILABLE',
              'price': 1000,
            }
          ],
        },
      _ => {'success': true, 'data': []},
    };

    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void registerMultiRoleWorkflowTests() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN', null);
  });

  testWidgets(
    'Multi-role workflow verification: Login, Customer Refunds, Owner Slots, Admin Exceptions',
    (tester) async {
      final dio = Dio(BaseOptions(baseUrl: AppConstants.normalizeApiBaseUrl('https://demo.trycloudflare.com')))
        ..httpClientAdapter = MockWorkflowBackendAdapter();

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [apiClientProvider.overrideWithValue(dio)],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.text('Send OTP'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      await tester.tap(find.text('Password'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(2));

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [apiClientProvider.overrideWithValue(dio)],
          child: const MaterialApp(home: UserRefundsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Solapur Premier Demo Turf'), findsOneWidget);
      expect(find.textContaining('rfnd_test_112233'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            apiClientProvider.overrideWithValue(dio),
            myTurfsProvider.overrideWith(
              (ref) async => [
                const TurfListing(
                  turfId: 'turf-1',
                  turfName: 'Solapur Premier Demo Turf',
                  address: 'Hotgi Road',
                  city: 'Solapur',
                  state: 'Maharashtra',
                  pincode: '413003',
                  sportType: SportType.football,
                  surfaceType: SurfaceType.artificialGrass,
                  hourlyRate: 1000,
                  isActive: true,
                  ratingAverage: 4.9,
                  totalReviews: 15,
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

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [apiClientProvider.overrideWithValue(dio)],
          child: const MaterialApp(home: AdminRefundsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Refund Requests'), findsOneWidget);
      await tester.tap(find.text('Payment Exceptions'));
      await tester.pumpAndSettle();
      expect(find.text('LATE_PAYMENT_AFTER_EXPIRY'), findsOneWidget);
      expect(find.textContaining('pay_late_001'), findsOneWidget);
    },
  );
}

void main() {
  registerMultiRoleWorkflowTests();
}
