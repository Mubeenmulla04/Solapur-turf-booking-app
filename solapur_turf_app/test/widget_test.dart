import 'package:flutter_test/flutter_test.dart';
import 'package:solapur_turf_app/core/utils/formatters.dart';

void main() {
  group('Booking time calculations', () {
    test('midnight is zero minutes', () {
      expect(AppFormatters.parseTimeString('00:00:00'), 0);
    });
    test('afternoon time converts to minutes', () {
      expect(AppFormatters.parseTimeString('14:30:00'), 870);
    });
    test('adjacent slots share a boundary', () {
      expect(AppFormatters.parseTimeString('15:00:00'),
          AppFormatters.parseTimeString('15:00'));
    });
    test('a gap between slots is detectable', () {
      expect(AppFormatters.parseTimeString('15:30') -
          AppFormatters.parseTimeString('15:00'), 30);
    });
    test('last minute of day', () {
      expect(AppFormatters.parseTimeString('23:59'), 1439);
    });
  });
  group('Display formatting', () {
    test('whole hour duration', () {
      expect(AppFormatters.formatDuration(2), '2h');
    });
    test('fractional hour duration', () {
      expect(AppFormatters.formatDuration(2.5), '2h 30m');
    });
    test('booking status label', () {
      expect(AppFormatters.toTitleCase('CANCELLATION_REQUESTED'),
          'Cancellation Requested');
    });
    test('empty status label', () {
      expect(AppFormatters.toTitleCase(''), '');
    });
  });
}
