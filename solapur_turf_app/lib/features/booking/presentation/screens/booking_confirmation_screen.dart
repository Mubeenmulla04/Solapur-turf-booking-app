import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/booking.dart';

class BookingConfirmationScreen extends StatelessWidget {
  final Booking booking;

  const BookingConfirmationScreen({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    HapticFeedback.lightImpact();
    final pos = AppColors.positive(context);
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Gap(40),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: pos.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.panel),
                    border: Border.all(color: pos.withValues(alpha: 0.3)),
                  ),
                  child: Icon(Icons.check_rounded, color: pos, size: 32),
                ),
              ),
              const Gap(20),
              Text(
                'Booking confirmed',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w500,
                  color: inkPrimary,
                ),
              ),
              const Gap(8),
              Text(
                'Your slot is reserved.',
                style: TextStyle(fontSize: 15, color: inkSecondary),
              ),
              const Gap(32),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: hairline),
                ),
                child: Column(
                  children: [
                    _DetailRow(
                      label: 'Turf',
                      value: booking.turfName,
                      emphasize: true,
                    ),
                    Divider(height: 32, color: hairline),
                    _DetailRow(
                      label: 'Date',
                      value: AppFormatters.formatDate(
                          DateTime.parse(booking.bookingDate)),
                    ),
                    const Gap(16),
                    _DetailRow(
                      label: 'Time',
                      value:
                          '${AppFormatters.formatTimeString(booking.startTime)} - ${AppFormatters.formatTimeString(booking.endTime)}',
                    ),
                    const Gap(16),
                    _DetailRow(
                      label: 'Payment',
                      value: booking.paymentMethod.label,
                    ),
                    Divider(height: 32, color: hairline),
                    _DetailRow(
                      label: 'Total amount',
                      value: AppFormatters.formatCurrency(booking.totalAmount),
                      emphasize: true,
                      valueColor: accent,
                    ),
                  ],
                ),
              ),
              const Gap(32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => context.go('/user/bookings'),
                  child: const Text('View My Bookings'),
                ),
              ),
              const Gap(12),
              TextButton(
                onPressed: () => context.go('/user/dashboard'),
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final Color? valueColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.inkSecondary(context),
            fontSize: 14,
          ),
        ),
        const Gap(16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor ?? AppColors.inkPrimary(context),
              fontSize: 15,
              fontWeight: emphasize ? FontWeight.w600 : FontWeight.w500,
              fontFeatures: kTabularNums,
            ),
          ),
        ),
      ],
    );
  }
}
