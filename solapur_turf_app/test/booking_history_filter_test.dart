import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:solapur_turf_app/core/theme/app_theme.dart';
import 'package:solapur_turf_app/features/booking/domain/entities/booking.dart';
import 'package:solapur_turf_app/features/booking/presentation/providers/booking_provider.dart';
import 'package:solapur_turf_app/features/booking/presentation/screens/booking_history_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  testWidgets(
    'BookingHistoryScreen places recent/active bookings above cancelled and supports filters',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final sampleBookings = [
        // Future cancelled booking passed first from API
        const Booking(
          bookingId: 'bk-cancel-1',
          turfId: 't1',
          turfName: 'Cancelled Future Arena',
          bookingDate: '2026-12-30',
          startTime: '18:00:00',
          endTime: '19:00:00',
          totalAmount: 1000,
          onlineAmount: 1000,
          cashAmount: 0,
          paymentMethod: PaymentMethod.fullOnline,
          paymentStatus: PaymentStatus.refunded,
          bookingStatus: BookingStatus.cancelled,
        ),
        const Booking(
          bookingId: 'bk-done-1',
          turfId: 't2',
          turfName: 'Completed Past Arena',
          bookingDate: '2026-12-10',
          startTime: '08:00:00',
          endTime: '09:00:00',
          totalAmount: 900,
          onlineAmount: 900,
          cashAmount: 0,
          paymentMethod: PaymentMethod.fullOnline,
          paymentStatus: PaymentStatus.paid,
          bookingStatus: BookingStatus.completed,
        ),
        const Booking(
          bookingId: 'bk-active-1',
          turfId: 't3',
          turfName: 'Recent Confirmed Turf',
          bookingDate: '2026-12-20',
          startTime: '09:00:00',
          endTime: '10:00:00',
          totalAmount: 1000,
          onlineAmount: 1000,
          cashAmount: 0,
          paymentMethod: PaymentMethod.fullOnline,
          paymentStatus: PaymentStatus.paid,
          bookingStatus: BookingStatus.confirmed,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            myBookingsProvider.overrideWith((ref) async => sampleBookings),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const BookingHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Expand height (keeping narrow 360px width) to verify all 3 card positions together
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      await tester.pumpAndSettle();

      // Active confirmed turf is at top, cancelled is at the bottom
      final activeY = tester.getTopLeft(find.text('Recent Confirmed Turf')).dy;
      final completedY = tester.getTopLeft(find.text('Completed Past Arena')).dy;
      final cancelledY = tester.getTopLeft(find.text('Cancelled Future Arena')).dy;
      expect(activeY, lessThan(completedY));
      expect(completedY, lessThan(cancelledY));

      // Filter chips render with counts
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('Upcoming (1)'), findsOneWidget);
      expect(find.text('Pending (0)'), findsOneWidget);
      expect(find.text('Completed (1)'), findsOneWidget);
      expect(find.text('Cancelled (1)'), findsOneWidget);

      // Filter to Cancelled only (scroll horizontal chip strip first on 360px screen)
      await tester.ensureVisible(find.text('Cancelled (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelled (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Cancelled Future Arena'), findsOneWidget);
      expect(find.text('Recent Confirmed Turf'), findsNothing);

      // Filter to Pending (empty) and reset with Show All
      await tester.ensureVisible(find.text('Pending (0)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pending (0)'));
      await tester.pumpAndSettle();
      expect(find.text('No pending bookings'), findsOneWidget);
      await tester.tap(find.text('Show All'));
      await tester.pumpAndSettle();
      expect(find.text('Recent Confirmed Turf'), findsOneWidget);
    },
  );
}
