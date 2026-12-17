import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';

final myRefundsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/refunds/my-refunds', queryParameters: {'page': 1, 'limit': 50});
    final data = res.data is Map ? res.data['data'] : res.data;
    final list = (data is Map ? data['content'] : data) as List? ?? [];
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class UserRefundsScreen extends ConsumerWidget {
  const UserRefundsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refundsAsync = ref.watch(myRefundsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundLight,
        elevation: 0,
        title: const Text(
          'Refunds & Claims',
          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
      ),
      body: refundsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (e, _) => AppErrorWidget(
          message: e is Failure ? e.userMessage : e.toString(),
          onRetry: () => ref.invalidate(myRefundsProvider),
        ),
        data: (refunds) {
          if (refunds.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.receipt_long_outlined,
              title: 'No Refunds Yet',
              subtitle: 'Cancelled online bookings and approved refunds will appear here for live tracking.',
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(myRefundsProvider),
            color: AppColors.primary,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              itemCount: refunds.length,
              separatorBuilder: (_, __) => const Gap(14),
              itemBuilder: (_, index) {
                final r = refunds[index];
                final status = (r['status'] ?? 'REQUESTED').toString().toUpperCase();
                final color = switch (status) {
                  'PROCESSED' => AppColors.success,
                  'APPROVED' || 'PENDING' => AppColors.warning,
                  'REJECTED' || 'FAILED' || 'CANCELLED' => AppColors.error,
                  _ => AppColors.primary,
                };
                final amount = double.tryParse(
                      (r['approvedAmount'] ?? r['requestedAmount'] ?? 0).toString(),
                    ) ??
                    0;

                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.dividerLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              (r['turfName'] ?? 'Turf Booking').toString(),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                          StatusChip(label: status, color: color),
                        ],
                      ),
                      const Gap(6),
                      Text(
                        '${r['bookingReference'] ?? ''} • Method: ${r['refundMethod'] ?? 'ORIGINAL_PAYMENT'}',
                        style: const TextStyle(color: AppColors.textSecondaryLight, fontSize: 12),
                      ),
                      const Gap(12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppFormatters.formatCurrency(amount),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          if (r['requestedAt'] != null)
                            Text(
                              _formatTimestamp(r['requestedAt'].toString()),
                              style: const TextStyle(fontSize: 12, color: AppColors.textHint),
                            ),
                        ],
                      ),
                      if (r['gatewayRefundId'] != null &&
                          r['gatewayRefundId'].toString().isNotEmpty) ...[
                        const Gap(8),
                        Text(
                          'Gateway Ref: ${r['gatewayRefundId']}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondaryLight,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                      if (r['rejectionReason'] != null &&
                          r['rejectionReason'].toString().isNotEmpty) ...[
                        const Gap(6),
                        Text(
                          'Note: ${r['rejectionReason']}',
                          style: const TextStyle(fontSize: 12, color: AppColors.error),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
    );
  }

  String _formatTimestamp(String raw) {
    try {
      return DateFormat('d MMM, h:mm a').format(DateTime.parse(raw));
    } catch (_) {
      return raw;
    }
  }
}
