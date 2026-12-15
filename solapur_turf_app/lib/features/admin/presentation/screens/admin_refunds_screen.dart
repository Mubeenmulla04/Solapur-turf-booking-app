import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';

final _adminRefundsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/refunds/admin/all', queryParameters: {'page': 1, 'limit': 50});
    final data = res.data is Map ? res.data['data'] : res.data;
    final list = (data is Map ? data['content'] : data) as List? ?? [];
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

final _paymentExceptionsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/payments/exceptions');
    final data = res.data is Map ? res.data['data'] : res.data;
    final list = data as List? ?? [];
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class AdminRefundsScreen extends ConsumerWidget {
  const AdminRefundsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.backgroundLight,
        appBar: AppBar(
          backgroundColor: AppColors.backgroundLight,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
          title: const Text(
            'Refunds & Payment Exceptions',
            style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
          ),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondaryLight,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Refund Requests'),
              Tab(text: 'Payment Exceptions'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _RefundsTab(),
            _ExceptionsTab(),
          ],
        ),
      ),
    );
  }
}

class _RefundsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_adminRefundsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (e, _) => AppErrorWidget(
        message: e is Failure ? e.userMessage : e.toString(),
        onRetry: () => ref.invalidate(_adminRefundsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.currency_rupee_rounded,
            title: 'No Refund Records',
            subtitle: 'Customer refund requests appear here for verification and settlement.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_adminRefundsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Gap(12),
            itemBuilder: (_, i) {
              final r = items[i];
              final status = (r['status'] ?? 'REQUESTED').toString().toUpperCase();
              final canAct = status == 'REQUESTED' || status == 'PENDING' || status == 'FAILED';
              final amount = double.tryParse(
                    (r['approvedAmount'] ?? r['requestedAmount'] ?? 0).toString(),
                  ) ??
                  0;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.dividerLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r['bookingReference'] ?? ''} • ${r['userName'] ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        StatusChip(
                          label: status,
                          color: status == 'PROCESSED'
                              ? AppColors.success
                              : status == 'REJECTED' || status == 'FAILED'
                                  ? AppColors.error
                                  : AppColors.warning,
                        ),
                      ],
                    ),
                    const Gap(6),
                    Text(
                      '${r['turfName'] ?? ''} • ${r['refundMethod'] ?? 'ORIGINAL_PAYMENT'} • ${AppFormatters.formatCurrency(amount)}',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
                    ),
                    if (r['reason'] != null) ...[
                      const Gap(4),
                      Text(r['reason'].toString(), style: const TextStyle(fontSize: 12)),
                    ],
                    if (canAct) ...[
                      const Gap(12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _processRefund(context, ref, r['id'].toString(), 'REJECT'),
                              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                              child: const Text('Reject'),
                            ),
                          ),
                          const Gap(10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _processRefund(context, ref, r['id'].toString(), 'APPROVE'),
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                              child: const Text('Approve & Pay', style: TextStyle(color: Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    ] else if (status == 'PENDING' || r['gatewayStatus'] == 'pending') ...[
                      const Gap(8),
                      TextButton(
                        onPressed: () => _reconcile(context, ref, r['id'].toString()),
                        child: const Text('Reconcile with Gateway'),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _processRefund(BuildContext context, WidgetRef ref, String id, String action) async {
    try {
      await ref.read(apiClientProvider).patch('/refunds/$id/process', data: {
        'action': action,
        'notes': 'Reviewed by Admin',
      });
      ref.invalidate(_adminRefundsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Refund ${action.toLowerCase()}d'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _reconcile(BuildContext context, WidgetRef ref, String id) async {
    try {
      await ref.read(apiClientProvider).post('/refunds/$id/reconcile');
      ref.invalidate(_adminRefundsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reconciliation failed: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }
}

class _ExceptionsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_paymentExceptionsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (e, _) => AppErrorWidget(
        message: e is Failure ? e.userMessage : e.toString(),
        onRetry: () => ref.invalidate(_paymentExceptionsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.check_circle_outline_rounded,
            title: 'No Payment Exceptions',
            subtitle: 'Delayed captures and mismatched webhook payments appear here for reconciliation.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_paymentExceptionsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Gap(12),
            itemBuilder: (_, i) {
              final ex = items[i];
              final status = (ex['status'] ?? 'OPEN').toString().toUpperCase();
              final amount = double.tryParse((ex['amount'] ?? 0).toString()) ?? 0;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.dividerLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (ex['exceptionType'] ?? 'EXCEPTION').toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                        StatusChip(
                          label: status,
                          color: status == 'OPEN' ? AppColors.error : AppColors.success,
                        ),
                      ],
                    ),
                    const Gap(6),
                    Text(
                      'Amount: ${AppFormatters.formatCurrency(amount)} • Payment: ${ex['gatewayPaymentId'] ?? 'N/A'}',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
                    ),
                    if (ex['resolutionNotes'] != null) ...[
                      const Gap(6),
                      Text(ex['resolutionNotes'].toString(), style: const TextStyle(fontSize: 12)),
                    ],
                    if (status == 'OPEN') ...[
                      const Gap(10),
                      ElevatedButton(
                        onPressed: () async {
                          try {
                            await ref.read(apiClientProvider).patch(
                              '/payments/exceptions/${ex['id']}/resolve',
                              data: {
                                'status': 'REFUNDED',
                                'resolutionNotes': 'Refunded & reconciled by Admin',
                              },
                            );
                            ref.invalidate(_paymentExceptionsProvider);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Payment exception resolved'),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        child: const Text('Mark Refunded / Resolved', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
