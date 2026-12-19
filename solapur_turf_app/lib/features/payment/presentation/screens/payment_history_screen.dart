import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../booking/domain/entities/booking.dart';
import '../../../booking/presentation/providers/booking_provider.dart';

class PaymentHistoryScreen extends ConsumerWidget {
  const PaymentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);
    final hairline = AppColors.hairline(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        backgroundColor: AppColors.canvas(context),
        foregroundColor: AppColors.inkPrimary(context),
        elevation: 0,
        title: const Text(
          'Payment History',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/user/profile');
            }
          },
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: hairline),
        ),
      ),
      body: bookingsAsync.when(
        loading: () => const AppLoadingIndicator(message: 'Loading payments...'),
        error: (err, _) => AppErrorWidget(
          message: 'Unable to load payment history.',
          onRetry: () => ref.invalidate(myBookingsProvider),
        ),
        data: (bookings) {
          if (bookings.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.receipt_long_outlined,
              title: 'No payment transactions yet',
              subtitle: 'Completed and pending UPI booking payments will appear here.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(myBookingsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: bookings.length,
              separatorBuilder: (_, __) => const Gap(12),
              itemBuilder: (context, index) {
                final b = bookings[index];
                final statusColor = switch (b.paymentStatus) {
                  PaymentStatus.paid => AppColors.positive(context),
                  PaymentStatus.failed => AppColors.negative(context),
                  PaymentStatus.refunded => Colors.blueAccent,
                  _ => AppColors.warning,
                };
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              b.turfName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: AppColors.inkPrimary(context),
                              ),
                            ),
                          ),
                          Text(
                            AppFormatters.formatCurrency(b.totalAmount),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularNums,
                              color: AppColors.inkPrimary(context),
                            ),
                          ),
                        ],
                      ),
                      const Gap(6),
                      Text(
                        '${b.bookingDate} • ${b.startTime} - ${b.endTime}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSecondary(context),
                        ),
                      ),
                      const Gap(10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(AppRadii.tag),
                            ),
                            child: Text(
                              b.paymentStatus.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ),
                          Text(
                            (b.paymentProvider ?? 'CASHFREE').toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.inkMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
