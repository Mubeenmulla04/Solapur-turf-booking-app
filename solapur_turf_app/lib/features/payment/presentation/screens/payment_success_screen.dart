import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/repositories/cashfree_payment_repository.dart';

class PaymentSuccessScreen extends StatelessWidget {
  final String turfName;
  final String bookingDate;
  final String timeRange;
  final CashfreeVerificationResult verification;

  const PaymentSuccessScreen({
    super.key,
    required this.turfName,
    required this.bookingDate,
    required this.timeRange,
    required this.verification,
  });

  @override
  Widget build(BuildContext context) {
    final hairline = AppColors.hairline(context);
    final positive = AppColors.positive(context);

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
                  color: positive.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_rounded, size: 38, color: positive),
              ),
              const Gap(20),
              Text(
                'Booking Confirmed!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              const Gap(6),
              Text(
                'Payment verified with Cashfree',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              const Gap(24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: hairline),
                ),
                child: Column(
                  children: [
                    _DetailRow(label: 'Turf', value: turfName),
                    const Gap(8),
                    _DetailRow(label: 'Date', value: bookingDate),
                    const Gap(8),
                    _DetailRow(label: 'Slot', value: timeRange),
                    const Gap(8),
                    _DetailRow(
                      label: 'Amount Paid',
                      value: AppFormatters.formatCurrency(verification.amount),
                    ),
                    if (verification.cfPaymentId != null) ...[
                      const Gap(8),
                      _DetailRow(
                        label: 'Payment Ref',
                        value: verification.cfPaymentId!,
                      ),
                    ],
                    if (verification.bankReference != null &&
                        verification.bankReference!.isNotEmpty) ...[
                      const Gap(8),
                      _DetailRow(
                        label: 'Bank UTR',
                        value: verification.bankReference!,
                      ),
                    ],
                  ],
                ),
              ),
              const Gap(28),
              AppButton(
                label: 'View My Bookings',
                leadingIcon: Icons.confirmation_number_outlined,
                onPressed: () => context.go('/user/bookings'),
              ),
              const Gap(12),
              AppButton(
                label: 'Back to Home',
                isOutlined: true,
                onPressed: () => context.go('/user/home'),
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
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13, color: AppColors.inkSecondary(context)),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              fontFeatures: kTabularNums,
              color: AppColors.inkPrimary(context),
            ),
          ),
        ),
      ],
    );
  }
}
