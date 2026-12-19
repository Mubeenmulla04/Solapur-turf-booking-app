import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

class PaymentProcessingScreen extends StatelessWidget {
  final String orderId;
  final double amount;

  const PaymentProcessingScreen({
    super.key,
    required this.orderId,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  strokeWidth: 3,
                  color: AppColors.accent(context),
                ),
                const Gap(24),
                Text(
                  'Verifying UPI Payment...',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                const Gap(8),
                Text(
                  'Confirming ${AppFormatters.formatCurrency(amount)} with Cashfree server. Do not press back.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                if (orderId.isNotEmpty) ...[
                  const Gap(14),
                  Text(
                    'Order: $orderId',
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: kTabularNums,
                      color: AppColors.inkMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
