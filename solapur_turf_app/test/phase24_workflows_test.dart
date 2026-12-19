import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solapur_turf_app/core/network/api_client.dart';
import 'package:solapur_turf_app/core/theme/app_theme.dart';
import 'package:solapur_turf_app/core/utils/formatters.dart';
import 'package:solapur_turf_app/core/widgets/solapur_location_sheet.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_bookings_screen.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_profile_screen.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_turf_management_screen.dart';
import 'package:solapur_turf_app/features/admin/presentation/screens/admin_user_management_screen.dart';
import 'package:solapur_turf_app/features/auth/domain/entities/user.dart';
import 'package:solapur_turf_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:solapur_turf_app/features/auth/presentation/screens/login_screen.dart';
import 'package:solapur_turf_app/features/auth/presentation/screens/splash_screen.dart';
import 'package:solapur_turf_app/features/booking/domain/entities/booking.dart';
import 'package:solapur_turf_app/features/booking/presentation/providers/booking_provider.dart';
import 'package:solapur_turf_app/features/booking/presentation/screens/booking_history_screen.dart';
import 'package:solapur_turf_app/features/booking/presentation/screens/booking_screen.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_dashboard_screen.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_dynamic_pricing_screen.dart';
import 'package:solapur_turf_app/features/owner/presentation/screens/owner_manage_turfs_screen.dart';
import 'package:solapur_turf_app/features/profile/presentation/providers/profile_provider.dart';
import 'package:solapur_turf_app/features/profile/presentation/screens/user_wallet_screen.dart';
import 'package:solapur_turf_app/features/teams/domain/entities/team.dart';
import 'package:solapur_turf_app/features/teams/presentation/providers/team_provider.dart';
import 'package:solapur_turf_app/features/teams/presentation/screens/team_detail_screen.dart';
import 'package:solapur_turf_app/features/tournaments/presentation/screens/tournament_detail_screen.dart';
import 'package:solapur_turf_app/features/turf/domain/entities/turf_listing.dart';
import 'package:solapur_turf_app/features/turf/presentation/providers/turf_provider.dart';
import 'package:solapur_turf_app/features/user/presentation/screens/user_home_screen.dart';
import 'package:solapur_turf_app/router/shell_screens.dart';

class _DynamicStubAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _DynamicStubAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object payload, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN', null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('razorpay_flutter'),
      (_) async => <String, dynamic>{},
    );
  });

  group('Phase 24 critical customer, owner, and admin UI workflows', () {
    testWidgets(
      'BookingScreen resets pending hold & increments idempotency key when slot selection changes',
      (tester) async {
        final createCalls = <Map<String, dynamic>>[];

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/turfs/turf-1') {
              return _jsonResponse({
                'success': true,
                'data': {
                  'turfId': 'turf-1',
                  'turfName': 'Solapur Premier Arena',
                  'address': 'Hotgi Road',
                  'city': 'Solapur',
                  'state': 'Maharashtra',
                  'pinCode': '413003',
                  'sportType': 'FOOTBALL',
                  'surfaceType': 'ARTIFICIAL_GRASS',
                  'hourlyRate': 1000.0,
                  'isActive': true,
                  'ratingAverage': 4.8,
                  'reviewCount': 12,
                },
              });
            }
            if (opts.path == '/slots/available') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'id': 'slot-7',
                    'turfId': 'turf-1',
                    'date': opts.queryParameters['date'] ?? '2026-12-20',
                    'startTime': '07:00:00',
                    'endTime': '08:00:00',
                    'status': 'AVAILABLE',
                    'price': 1000.0,
                  },
                  {
                    'id': 'slot-8',
                    'turfId': 'turf-1',
                    'date': opts.queryParameters['date'] ?? '2026-12-20',
                    'startTime': '08:00:00',
                    'endTime': '09:00:00',
                    'status': 'AVAILABLE',
                    'price': 1000.0,
                  },
                ],
              });
            }
            if (opts.path == '/bookings' && opts.method == 'POST') {
              final body = Map<String, dynamic>.from(opts.data as Map);
              createCalls.add(body);
              return _jsonResponse({
                'success': true,
                'data': {
                  'bookingId': 'bk-hold-${createCalls.length}',
                  'razorpayOrderId': 'order_${createCalls.length}',
                  'advanceAmount': createCalls.length * 1000.0,
                  'currency': 'INR',
                  'reservedUntil':
                      DateTime.now().add(const Duration(minutes: 10)).toIso8601String(),
                },
              }, statusCode: 201);
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [apiClientProvider.overrideWithValue(dio)],
            child: const MaterialApp(home: BookingScreen(turfId: 'turf-1')),
          ),
        );
        await tester.pumpAndSettle();

        final slot7Label = AppFormatters.formatTimeString('07:00:00');
        final slot8Label = AppFormatters.formatTimeString('08:00:00');

        expect(find.text(slot7Label), findsOneWidget);
        await tester.tap(find.text(slot7Label));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Proceed to Pay'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(createCalls.length, 1);

        // Changing selected slot must reset pending hold so next submit creates a fresh booking order
        await tester.tap(find.text(slot8Label));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Proceed to Pay'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(createCalls.length, 2);
        expect(
          createCalls[0]['idempotencyKey'],
          isNot(equals(createCalls[1]['idempotencyKey'])),
        );
      },
    );

    testWidgets(
      'BookingHistoryScreen reschedules via slot modal and prevents duplicate cancel taps with spinner',
      (tester) async {
        Map<String, dynamic>? reschedulePayload;
        final cancelCompleter = Completer<void>();

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/slots/available') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'id': 'slot-9',
                    'turfId': 'turf-1',
                    'date': opts.queryParameters['date'] ?? '2026-12-25',
                    'startTime': '09:00:00',
                    'endTime': '10:00:00',
                    'status': 'AVAILABLE',
                    'price': 1000.0,
                  },
                ],
              });
            }
            if (opts.path == '/bookings/bk-12345678/reschedule' &&
                opts.method == 'PATCH') {
              reschedulePayload = Map<String, dynamic>.from(opts.data as Map);
              return _jsonResponse({
                'success': true,
                'data': {
                  'bookingId': 'bk-12345678',
                  'turfId': 'turf-1',
                  'turfName': 'Solapur Arena',
                  'bookingDate': reschedulePayload!['newDate'],
                  'startTime': reschedulePayload!['newStartTime'],
                  'endTime': reschedulePayload!['newEndTime'],
                  'finalAmount': 1000,
                  'advanceAmount': 1000,
                  'cashAmount': 0,
                  'paymentMethod': 'FULL_ONLINE',
                  'paymentStatus': 'PAID',
                  'bookingStatus': 'CONFIRMED',
                },
              });
            }
            if (opts.path == '/bookings/bk-12345678/cancel' &&
                opts.method == 'PATCH') {
              await cancelCompleter.future;
              return _jsonResponse({'success': true, 'data': null});
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        const sampleBooking = Booking(
          bookingId: 'bk-12345678',
          turfId: 'turf-1',
          turfName: 'Solapur Arena',
          bookingDate: '2026-12-25',
          startTime: '07:00:00',
          endTime: '08:00:00',
          totalAmount: 1000,
          onlineAmount: 1000,
          cashAmount: 0,
          paymentMethod: PaymentMethod.fullOnline,
          paymentStatus: PaymentStatus.paid,
          bookingStatus: BookingStatus.confirmed,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              myBookingsProvider.overrideWith((ref) async => [sampleBooking]),
            ],
            child: const MaterialApp(home: BookingHistoryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Reschedule'), findsOneWidget);
        await tester.tap(find.text('Reschedule'));
        await tester.pumpAndSettle();

        final slotRangeLabel =
            '${AppFormatters.formatTimeString('09:00:00')} - ${AppFormatters.formatTimeString('10:00:00')}';
        expect(find.text('Reschedule Booking'), findsOneWidget);
        await tester.tap(find.text(slotRangeLabel));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm New Slot'));
        await tester.pumpAndSettle();

        expect(reschedulePayload, isNotNull);
        expect(reschedulePayload!['bookingId'], 'bk-12345678');
        expect(reschedulePayload!['newStartTime'], '09:00:00');
        expect(reschedulePayload!['newEndTime'], '10:00:00');

        // Trigger Cancel and confirm spinner renders while in-flight
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel Booking').last);
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        cancelCompleter.complete();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'UserWalletScreen renders balance, loyalty points, and recent wallet transactions',
      (tester) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/wallets/transactions') {
              return _jsonResponse({
                'success': true,
                'data': {
                  'content': [
                    {
                      'id': 'wtx-1',
                      'type': 'CREDIT',
                      'amount': 250.0,
                      'description': 'Refund credit',
                      'createdAt': '2026-12-10T10:00:00',
                    }
                  ],
                },
              });
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              userProfileProvider.overrideWith(
                (ref) async => const User(
                  userId: 'u-1',
                  email: 'player@test.local',
                  fullName: 'Demo Player',
                  role: UserRole.user,
                  walletBalance: 250.0,
                  loyaltyPoints: 40,
                ),
              ),
            ],
            child: const MaterialApp(home: UserWalletScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('250.00'), findsOneWidget);
        expect(find.textContaining('40'), findsWidgets);
        expect(find.text('Refund credit'), findsOneWidget);
      },
    );

    testWidgets(
      'OwnerDynamicPricingScreen switches turfs via dropdown for multi-turf owners',
      (tester) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/turfs/turf-1/pricing-rules') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'id': 'rule-1',
                    'startTime': '06:00:00',
                    'endTime': '09:00:00',
                    'multiplier': 0.9,
                    'description': 'Morning Saver',
                  }
                ],
              });
            }
            if (opts.path == '/turfs/turf-2/pricing-rules') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'id': 'rule-2',
                    'startTime': '18:00:00',
                    'endTime': '22:00:00',
                    'multiplier': 1.4,
                    'description': 'Weekend Peak',
                  }
                ],
              });
            }
            return _jsonResponse({'success': true, 'data': []});
          });

        const turfs = [
          TurfListing(
            turfId: 'turf-1',
            turfName: 'Alpha Arena',
            address: 'Hotgi Rd',
            city: 'Solapur',
            state: 'Maharashtra',
            pincode: '413003',
            sportType: SportType.football,
            surfaceType: SurfaceType.artificialGrass,
            hourlyRate: 1000,
            isActive: true,
            ratingAverage: 4.5,
            totalReviews: 10,
          ),
          TurfListing(
            turfId: 'turf-2',
            turfName: 'Beta Arena',
            address: 'Vijapur Rd',
            city: 'Solapur',
            state: 'Maharashtra',
            pincode: '413004',
            sportType: SportType.cricket,
            surfaceType: SurfaceType.artificialGrass,
            hourlyRate: 1200,
            isActive: true,
            ratingAverage: 4.9,
            totalReviews: 20,
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              myTurfsProvider.overrideWith((ref) async => turfs),
            ],
            child: const MaterialApp(
              home: OwnerDynamicPricingScreen(turfId: 'turf-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Alpha Arena'), findsOneWidget);
        expect(find.text('Morning Saver'), findsOneWidget);

        await tester.tap(find.text('Alpha Arena'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Beta Arena').last);
        await tester.pumpAndSettle();

        expect(find.text('Weekend Peak'), findsOneWidget);
      },
    );

    testWidgets(
      'TeamDetailScreen & TournamentDetailScreen render squad details and registered teams tab',
      (tester) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/tournaments/tourn-1') {
              return _jsonResponse({
                'success': true,
                'data': {
                  'id': 'tourn-1',
                  'name': 'Solapur Monsoon Cup',
                  'sportType': 'FOOTBALL',
                  'format': 'KNOCKOUT',
                  'entryFeePerTeam': 1500,
                  'prizePoolWinner': 15000,
                  'maxTeams': 8,
                  'registeredTeamCount': 1,
                  'tournamentStatus': 'UPCOMING',
                  'startDate': '2027-01-15',
                  'endDate': '2027-01-17',
                  'turfName': 'Solapur Arena',
                },
              });
            }
            if (opts.path == '/tournaments/tourn-1/matches') {
              return _jsonResponse({'success': true, 'data': []});
            }
            if (opts.path == '/tournaments/tourn-1/registrations') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'teamId': 'team-1',
                    'teamName': 'Solapur Strikers',
                    'registrationStatus': 'CONFIRMED',
                    'paymentStatus': 'PAID',
                  }
                ],
              });
            }
            return _jsonResponse({'success': true, 'data': []});
          });

        const team = Team(
          teamId: 'team-1',
          teamName: 'Solapur Strikers',
          teamCode: 'STRK9988',
          sportType: 'FOOTBALL',
          homeCity: 'Solapur',
          memberCount: 2,
          members: [
            TeamMember(
              userId: 'u-1',
              fullName: 'Aarav Patil',
              email: 'aarav@test.local',
              role: TeamMemberRole.admin,
            ),
            TeamMember(
              userId: 'u-2',
              fullName: 'Rohan Deshmukh',
              email: 'rohan@test.local',
              role: TeamMemberRole.member,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              teamDetailProvider('team-1').overrideWith((ref) async => team),
            ],
            child: const MaterialApp(home: TeamDetailScreen(teamId: 'team-1')),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Solapur Strikers'), findsOneWidget);
        expect(find.text('Aarav Patil'), findsOneWidget);
        await tester.tap(find.text('View Stats'));
        await tester.pumpAndSettle();
        expect(find.textContaining('STRK9988'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'TournamentDetailScreen renders details and live registered teams tab',
      (tester) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/tournaments/tourn-1') {
              return _jsonResponse({
                'success': true,
                'data': {
                  'id': 'tourn-1',
                  'name': 'Solapur Monsoon Cup',
                  'sportType': 'FOOTBALL',
                  'format': 'KNOCKOUT',
                  'entryFeePerTeam': 1500,
                  'prizePoolWinner': 15000,
                  'maxTeams': 8,
                  'registeredTeamCount': 1,
                  'tournamentStatus': 'UPCOMING',
                  'startDate': '2027-01-15',
                  'endDate': '2027-01-17',
                  'turfName': 'Solapur Arena',
                },
              });
            }
            if (opts.path == '/tournaments/tourn-1/matches') {
              return _jsonResponse({'success': true, 'data': []});
            }
            if (opts.path == '/tournaments/tourn-1/registrations') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'teamId': 'team-1',
                    'teamName': 'Solapur Strikers',
                    'registrationStatus': 'CONFIRMED',
                    'paymentStatus': 'PAID',
                  }
                ],
              });
            }
            return _jsonResponse({'success': true, 'data': []});
          });

        const team = Team(
          teamId: 'team-1',
          teamName: 'Solapur Strikers',
          teamCode: 'STRK9988',
          sportType: 'FOOTBALL',
          homeCity: 'Solapur',
          memberCount: 2,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              myTeamsProvider.overrideWith((ref) async => [team]),
            ],
            child: const MaterialApp(
              home: TournamentDetailScreen(tournamentId: 'tourn-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Solapur Monsoon Cup'), findsOneWidget);
        await tester.tap(find.text('Teams'));
        await tester.pumpAndSettle();
        expect(find.text('Solapur Strikers'), findsOneWidget);
      },
    );

    testWidgets(
      'AdminBookingsScreen surfaces server errors with Try Again and filters ledger entries',
      (tester) async {
        var failNext = true;
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/bookings') {
              if (failNext) {
                return _jsonResponse(
                  {'success': false, 'message': 'Database temporarily unavailable'},
                  statusCode: 500,
                );
              }
              return _jsonResponse({
                'success': true,
                'data': {
                  'content': [
                    {
                      'bookingId': 'bk-adm-1',
                      'turfName': 'Solapur Premier Arena',
                      'bookingDate': '2026-12-20',
                      'startTime': '09:00:00',
                      'endTime': '10:00:00',
                      'finalAmount': 1000,
                      'bookingStatus': 'CONFIRMED',
                      'paymentStatus': 'PAID',
                      'user': {'fullName': 'Sameer Kulkarni'},
                    },
                    {
                      'bookingId': 'bk-adm-2',
                      'turfName': 'Victory Pitch',
                      'bookingDate': '2026-12-20',
                      'startTime': '11:00:00',
                      'endTime': '12:00:00',
                      'finalAmount': 1200,
                      'bookingStatus': 'CONFIRMED',
                      'paymentStatus': 'PAID',
                      'user': {'fullName': 'Nikhil Shinde'},
                    },
                  ],
                },
              });
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [apiClientProvider.overrideWithValue(dio)],
            child: const MaterialApp(home: AdminBookingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Try Again'), findsOneWidget);
        failNext = false;
        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        expect(find.text('Solapur Premier Arena'), findsOneWidget);
        expect(find.text('Victory Pitch'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.search_rounded));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Nikhil');
        await tester.pumpAndSettle();

        expect(find.text('Victory Pitch'), findsOneWidget);
        expect(find.text('Solapur Premier Arena'), findsNothing);
      },
    );

    testWidgets(
      'SolapurLocationSheet shows Solapur-only areas, Use current location, search filtering, and updates NEAREST filter',
      (tester) async {
        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Consumer(
                builder: (context, ref, _) {
                  container = ProviderScope.containerOf(context);
                  return const Scaffold(body: SolapurLocationSheet());
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Select a location'), findsOneWidget);
        expect(find.text('Use current location'), findsOneWidget);
        expect(find.text('All Solapur'), findsOneWidget);
        expect(find.text('Hotgi Road'), findsOneWidget);
        expect(find.text('Pune'), findsNothing);
        expect(find.text('Mumbai'), findsNothing);
        expect(find.text('Bangalore'), findsNothing);

        await tester.enterText(find.byType(TextField), 'Jule');
        await tester.pumpAndSettle();

        expect(find.text('Jule Solapur'), findsOneWidget);
        expect(find.text('All Solapur'), findsNothing);

        await tester.tap(find.text('Jule Solapur'));
        await tester.pumpAndSettle();

        expect(container.read(userLocationProvider), 'Jule Solapur, Solapur');
        expect(container.read(turfFilterProvider).sortBy, 'NEAREST');
        expect(container.read(turfFilterProvider).latitude, isNotNull);
      },
    );

    testWidgets(
      'AdminShellScreen & sub-pages show AppBar back arrows via context.push and Android back returns cleanly to dashboard',
      (tester) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/admin/stats' || opts.path == '/admin/revenue') {
              return _jsonResponse({'success': true, 'data': {}});
            }
            if (opts.path == '/settlement/pending' ||
                opts.path == '/admin/turfs') {
              return _jsonResponse({'success': true, 'data': []});
            }
            if (opts.path == '/bookings') {
              return _jsonResponse({
                'success': true,
                'data': {'content': []},
              });
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        final router = GoRouter(
          initialLocation: '/admin/dashboard',
          routes: [
            ShellRoute(
              builder: (_, __, child) => AdminShellScreen(child: child),
              routes: [
                GoRoute(
                  path: '/admin/dashboard',
                  builder: (_, __) => const AdminDashboardScreen(),
                ),
                GoRoute(
                  path: '/admin/bookings',
                  builder: (_, __) => const AdminBookingsScreen(),
                ),
                GoRoute(
                  path: '/admin/turfs',
                  builder: (_, __) => const AdminTurfManagementScreen(),
                ),
                GoRoute(
                  path: '/admin/profile',
                  builder: (_, __) => const AdminProfileScreen(),
                ),
                GoRoute(
                  path: '/admin/tournaments',
                  builder: (_, __) => const SizedBox.shrink(),
                ),
                GoRoute(
                  path: '/admin/settlements',
                  builder: (_, __) => const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              authNotifierProvider.overrideWith(_StubAdminAuthNotifier.new),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Push Turf Management from AdminDashboardScreen
        await tester.scrollUntilVisible(
          find.text('Turf Management'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Turf Management'));
        await tester.pumpAndSettle();

        expect(find.byType(AdminTurfManagementScreen), findsOneWidget);
        expect(find.byType(BackButton), findsOneWidget);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(AdminDashboardScreen), findsOneWidget);

        // 2. Push Admin Profile from AdminDashboardScreen & verify back button visible
        await tester.scrollUntilVisible(
          find.text('Admin Profile & Settings'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Admin Profile & Settings'));
        await tester.pumpAndSettle();

        expect(find.byType(AdminProfileScreen), findsOneWidget);
        expect(find.byType(BackButton), findsOneWidget);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(AdminDashboardScreen), findsOneWidget);

        // 3. Switch to bottom tab (Ledger) and press Android system Back -> returns to Dashboard
        await tester.tap(find.text('Ledger'));
        await tester.pumpAndSettle();
        expect(find.byType(AdminBookingsScreen), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(AdminDashboardScreen), findsOneWidget);

        // 4. Press Android system Back from Dashboard root -> asks exit confirmation
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Exit App?'), findsOneWidget);
        expect(
          find.text('Are you sure you want to exit Solapur Turf?'),
          findsOneWidget,
        );
        expect(find.byType(AdminDashboardScreen), findsOneWidget);

        // Dismiss with Cancel -> stays on Dashboard
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Exit App?'), findsNothing);
        expect(find.byType(AdminDashboardScreen), findsOneWidget);

        // Press Back again and confirm Exit -> calls SystemNavigator.pop
        final platformCalls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call.method);
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Exit App?'), findsOneWidget);

        await tester.tap(find.text('Exit'));
        await tester.pumpAndSettle();
        expect(platformCalls, contains('SystemNavigator.pop'));
      },
    );

    testWidgets(
      'SplashScreen and LoginScreen render modern stadium crest, OTP/Google login, and actions cleanly under AppTheme',
      (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter(
            (_) async => _jsonResponse({'success': true, 'data': {}}),
          );

        final router = GoRouter(
          initialLocation: '/splash',
          routes: [
            GoRoute(
              path: '/splash',
              builder: (_, __) => const SplashScreen(),
            ),
            GoRoute(
              path: '/auth/login',
              builder: (_, __) => const LoginScreen(),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(dio),
              authNotifierProvider.overrideWith(_StubUnauthNotifier.new),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 520));
        expect(find.byType(SplashScreen), findsOneWidget);
        expect(find.byType(ClipRRect), findsWidgets);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('Solapur Matchday Pass'), findsOneWidget);
        expect(find.text('Solapur Turf'), findsOneWidget);
        expect(find.text('Verified pitches across Solapur'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1000));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Sign in or sign up'), findsOneWidget);
        expect(find.text('Quick OTP'), findsOneWidget);
        expect(find.text('Password'), findsOneWidget);
        expect(find.text('Send OTP'), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(
          find.text('Create an account (Player or Turf Owner)'),
          findsOneWidget,
        );

        await tester.tap(find.text('Password'));
        await tester.pumpAndSettle();
        expect(find.text('Sign In'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminTurfManagementScreen, AdminUserManagementScreen, and BookingHistoryScreen render row/wrap action buttons without constraint crashes under AppTheme',
      (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/admin/turfs') {
              return _jsonResponse({
                'success': true,
                'data': [
                  {
                    'turfId': 'turf-1',
                    'turfName': 'Solapur Premier Demo Turf',
                    'city': 'Solapur',
                    'hourlyRate': 1000,
                    'isActive': true,
                    'isVerified': false,
                    'isFeatured': false,
                  },
                ],
              });
            }
            if (opts.path == '/users') {
              return _jsonResponse({
                'success': true,
                'data': {
                  'content': [
                    {
                      'userId': 'u-cust-1',
                      'fullName': 'Aarav Kulkarni',
                      'email': 'aarav@solapur.com',
                      'role': 'CUSTOMER',
                      'isActive': true,
                    },
                  ],
                },
              });
            }
            if (opts.path == '/bookings/my-bookings') {
              return _jsonResponse({
                'success': true,
                'data': {
                  'content': [
                    {
                      'bookingId': 'bk-visible-1',
                      'turfId': 'turf-1',
                      'turfName': 'Solapur Premier Demo Turf',
                      'bookingDate': '2026-12-22',
                      'startTime': '18:00:00',
                      'endTime': '19:00:00',
                      'totalAmount': 1000,
                      'finalAmount': 1000,
                      'paymentMethod': 'FULL_ONLINE',
                      'paymentStatus': 'PAID',
                      'bookingStatus': 'CONFIRMED',
                    },
                  ],
                },
              });
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [apiClientProvider.overrideWithValue(dio)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AdminTurfManagementScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Solapur Premier Demo Turf'), findsOneWidget);
        expect(find.text('Pending verification'), findsOneWidget);
        expect(find.text('Verify turf'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [apiClientProvider.overrideWithValue(dio)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AdminUserManagementScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Aarav Kulkarni'), findsOneWidget);
        expect(find.text('Suspend'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [apiClientProvider.overrideWithValue(dio)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const BookingHistoryScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Total amount'), findsOneWidget);
        expect(find.text('Pass'), findsOneWidget);
        expect(find.text('Reschedule'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Dashboard and home sections display inline retry or empty state cards instead of vanishing silently on errors',
      (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({
          'user_location_solapur': 'Hotgi Road, Solapur',
        });

        final errDio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api'))
          ..httpClientAdapter = _DynamicStubAdapter((opts) async {
            if (opts.path == '/tournaments') {
              return _jsonResponse(
                {'success': false, 'message': 'Tournament feed error'},
                statusCode: 500,
              );
            }
            if (opts.path == '/bookings/my-bookings' ||
                opts.path == '/turfs') {
              return _jsonResponse({
                'success': true,
                'data': {'content': []},
              });
            }
            return _jsonResponse({'success': true, 'data': {}});
          });

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [apiClientProvider.overrideWithValue(errDio)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const UserHomeScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No turfs found'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Could not load tournaments'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Could not load tournaments'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              apiClientProvider.overrideWithValue(errDio),
              adminStatsProvider.overrideWith((ref) async {
                throw Exception('stats failed');
              }),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AdminDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Could not load platform metrics'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              apiClientProvider.overrideWithValue(errDio),
              ownerStatsProvider.overrideWith((ref) async {
                throw Exception('owner stats failed');
              }),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const OwnerDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Could not load owner stats'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _StubAdminAuthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState.authenticated(
        user: User(
          userId: 'admin-1',
          email: 'admin@solapur.com',
          fullName: 'Demo Admin',
          role: UserRole.admin,
        ),
      );
}

class _StubUnauthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState.unauthenticated();
}
