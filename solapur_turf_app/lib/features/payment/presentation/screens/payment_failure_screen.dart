import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import 'payment_screen.dart';

class PaymentFailureScreen extends StatelessWidget {
  final CashfreePaymentArgs args;
  final bool wasCancelled;
  final String errorMessage;

  const PaymentFailureScreen({
    super.key,
    required this.args,
    this.wasCancelled = false,
    required this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    final negative = AppColors.negative(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: negative.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  wasCancelled ? Icons.close_rounded : Icons.error_outline_rounded,
                  size: 38,
                  color: negative,
                ),
              ),
              const Gap(20),
              Text(
                wasCancelled ? 'Payment Cancelled' : 'Payment Failed',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              const Gap(10),
              Text(
                errorMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              const Gap(12),
              Text(
                'Your slot hold stays active for up to 10 minutes so you can safely retry UPI payment.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.inkMuted(context),
                ),
              ),
              const Gap(28),
              AppButton(
                label: 'Retry UPI Payment',
                leadingIcon: Icons.refresh_rounded,
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => PaymentScreen(
                        args: CashfreePaymentArgs(
                          bookingId: args.bookingId,
                          turfName: args.turfName,
                          bookingDate: args.bookingDate,
                          timeRange: args.timeRange,
                          amount: args.amount,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const Gap(12),
              AppButton(
                label: 'Back to My Bookings',
                isOutlined: true,
                onPressed: () => context.go('/user/bookings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
