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
    final res = await dio.get(
      '/refunds/my-refunds',
      queryParameters: {'page': 1, 'limit': 50},
    );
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
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);
    final neg = AppColors.negative(context);
    final pos = AppColors.positive(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Refunds and claims')),
        body: refundsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(myRefundsProvider),
          ),
          data: (refunds) {
            if (refunds.isEmpty) {
              return const EmptyStateWidget(
                icon: Icons.receipt_long_outlined,
                title: 'No refunds',
                subtitle: 'Cancelled online bookings and refunds appear here.',
              );
            }

            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(myRefundsProvider),
              color: accent,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                itemCount: refunds.length,
                separatorBuilder: (_, __) => const Gap(12),
                itemBuilder: (_, index) {
                  final r = refunds[index];
                  final status =
                      (r['status'] ?? 'REQUESTED').toString().toUpperCase();
                  final color = switch (status) {
                    'PROCESSED' => pos,
                    'APPROVED' || 'PENDING' => AppColors.warning,
                    'REJECTED' || 'FAILED' || 'CANCELLED' => neg,
                    _ => accent,
                  };
                  final amount = double.tryParse(
                        (r['approvedAmount'] ?? r['requestedAmount'] ?? 0)
                            .toString(),
                      ) ??
                      0;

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
                                (r['turfName'] ?? 'Turf Booking').toString(),
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16,
                                  color: inkPrimary,
                                ),
                              ),
                            ),
                            StatusChip(label: status, color: color),
                          ],
                        ),
                        const Gap(8),
                        Text(
                          '${r['bookingReference'] ?? ''} · Method: ${r['refundMethod'] ?? 'ORIGINAL_PAYMENT'}',
                          style: TextStyle(
                            color: inkSecondary,
                            fontSize: 12,
                            fontFeatures: kTabularNums,
                          ),
                        ),
                        const Gap(12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppFormatters.formatCurrency(amount),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                fontFeatures: kTabularNums,
                                color: accent,
                              ),
                            ),
                            if (r['requestedAt'] != null)
                              Text(
                                _formatTimestamp(r['requestedAt'].toString()),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontFeatures: kTabularNums,
                                  color: inkMuted,
                                ),
                              ),
                          ],
                        ),
                        if (r['gatewayRefundId'] != null &&
                            r['gatewayRefundId'].toString().isNotEmpty) ...[
                          const Gap(8),
                          Text(
                            'Gateway ref: ${r['gatewayRefundId']}',
                            style: TextStyle(
                              fontSize: 12,
                              color: inkSecondary,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                        if (r['rejectionReason'] != null &&
                            r['rejectionReason'].toString().isNotEmpty) ...[
                          const Gap(8),
                          Text(
                            'Note: ${r['rejectionReason']}',
                            style: TextStyle(fontSize: 12, color: neg),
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
