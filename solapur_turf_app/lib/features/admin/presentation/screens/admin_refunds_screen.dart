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
    final res = await dio
        .get('/refunds/admin/all', queryParameters: {'page': 1, 'limit': 50});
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
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          backgroundColor: AppColors.canvas(context),
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: AppColors.inkPrimary(context)),
          title: Text(
            'Refunds & Payment Exceptions',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: AppColors.inkPrimary(context),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(49),
            child: Column(
              children: [
                TabBar(
                  labelColor: AppColors.accent(context),
                  unselectedLabelColor: AppColors.inkSecondary(context),
                  indicatorColor: AppColors.accent(context),
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  tabs: const [
                    Tab(text: 'Refund Requests'),
                    Tab(text: 'Payment Exceptions'),
                  ],
                ),
                Divider(height: 1, color: AppColors.hairline(context)),
              ],
            ),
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
      loading: () => Center(
        child: CircularProgressIndicator(color: AppColors.accent(context)),
      ),
      error: (e, _) => AppErrorWidget(
        message: e is Failure ? e.userMessage : e.toString(),
        onRetry: () => ref.invalidate(_adminRefundsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.currency_rupee_rounded,
            title: 'No refund records',
            subtitle:
                'Customer refund requests appear here for verification and settlement.',
          );
        }
        return RefreshIndicator(
          color: AppColors.accent(context),
          onRefresh: () async => ref.invalidate(_adminRefundsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Gap(12),
            itemBuilder: (_, i) {
              final r = items[i];
              final status =
                  (r['status'] ?? 'REQUESTED').toString().toUpperCase();
              final canAct = status == 'REQUESTED' ||
                  status == 'PENDING' ||
                  status == 'FAILED';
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
                  border: Border.all(color: AppColors.hairline(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r['bookingReference'] ?? ''} • ${r['userName'] ?? ''}',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                              color: AppColors.inkPrimary(context),
                            ),
                          ),
                        ),
                        StatusChip(
                          label: status,
                          color: status == 'PROCESSED'
                              ? AppColors.positive(context)
                              : status == 'REJECTED' || status == 'FAILED'
                                  ? AppColors.negative(context)
                                  : AppColors.warning,
                        ),
                      ],
                    ),
                    const Gap(6),
                    Text(
                      '${r['turfName'] ?? ''} • ${r['refundMethod'] ?? 'ORIGINAL_PAYMENT'} • ${AppFormatters.formatCurrency(amount)}',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSecondary(context),
                        fontFeatures: kTabularNums,
                      ),
                    ),
                    if (r['reason'] != null) ...[
                      const Gap(6),
                      Text(
                        r['reason'].toString(),
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted(context),
                        ),
                      ),
                    ],
                    if (canAct) ...[
                      const Gap(12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _processRefund(
                                  context, ref, r['id'].toString(), 'REJECT'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.negative(context),
                                side: BorderSide(
                                    color: AppColors.negative(context)),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.control),
                                ),
                              ),
                              child: const Text('Reject'),
                            ),
                          ),
                          const Gap(12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _processRefund(
                                  context, ref, r['id'].toString(), 'APPROVE'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accent(context),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.control),
                                ),
                              ),
                              child: const Text('Approve & pay'),
                            ),
                          ),
                        ],
                      ),
                    ] else if (status == 'PENDING' ||
                        r['gatewayStatus'] == 'pending') ...[
                      const Gap(8),
                      TextButton(
                        onPressed: () =>
                            _reconcile(context, ref, r['id'].toString()),
                        child: const Text('Reconcile with gateway'),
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

  Future<void> _processRefund(
    BuildContext context,
    WidgetRef ref,
    String id,
    String action,
  ) async {
    try {
      await ref.read(apiClientProvider).patch('/refunds/$id/process', data: {
        'action': action,
        'notes': 'Reviewed by Admin',
      });
      ref.invalidate(_adminRefundsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Refund ${action.toLowerCase()}d'),
            backgroundColor: AppColors.positive(context),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    }
  }

  Future<void> _reconcile(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    try {
      await ref.read(apiClientProvider).post('/refunds/$id/reconcile');
      ref.invalidate(_adminRefundsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reconciliation failed: $e'),
            backgroundColor: AppColors.negative(context),
          ),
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
      loading: () => Center(
        child: CircularProgressIndicator(color: AppColors.accent(context)),
      ),
      error: (e, _) => AppErrorWidget(
        message: e is Failure ? e.userMessage : e.toString(),
        onRetry: () => ref.invalidate(_paymentExceptionsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.check_circle_outline_rounded,
            title: 'No payment exceptions',
            subtitle:
                'Delayed captures and mismatched webhook payments appear here for reconciliation.',
          );
        }
        return RefreshIndicator(
          color: AppColors.accent(context),
          onRefresh: () async => ref.invalidate(_paymentExceptionsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Gap(12),
            itemBuilder: (_, i) {
              final ex = items[i];
              final status = (ex['status'] ?? 'OPEN').toString().toUpperCase();
              final amount =
                  double.tryParse((ex['amount'] ?? 0).toString()) ?? 0;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: AppColors.hairline(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (ex['exceptionType'] ?? 'EXCEPTION').toString(),
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: AppColors.inkPrimary(context),
                            ),
                          ),
                        ),
                        StatusChip(
                          label: status,
                          color: status == 'OPEN'
                              ? AppColors.negative(context)
                              : AppColors.positive(context),
                        ),
                      ],
                    ),
                    const Gap(6),
                    Text(
                      'Amount: ${AppFormatters.formatCurrency(amount)} • Payment: ${ex['gatewayPaymentId'] ?? 'N/A'}',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSecondary(context),
                        fontFeatures: kTabularNums,
                      ),
                    ),
                    if (ex['resolutionNotes'] != null) ...[
                      const Gap(6),
                      Text(
                        ex['resolutionNotes'].toString(),
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted(context),
                        ),
                      ),
                    ],
                    if (status == 'OPEN') ...[
                      const Gap(12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            try {
                              await ref.read(apiClientProvider).patch(
                                '/payments/exceptions/${ex['id']}/resolve',
                                data: {
                                  'status': 'REFUNDED',
                                  'resolutionNotes':
                                      'Refunded & reconciled by Admin',
                                },
                              );
                              ref.invalidate(_paymentExceptionsProvider);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content:
                                        const Text('Payment exception resolved'),
                                    backgroundColor:
                                        AppColors.positive(context),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Error: $e'),
                                    backgroundColor:
                                        AppColors.negative(context),
                                  ),
                                );
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent(context),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadii.control),
                            ),
                          ),
                          child: const Text('Mark refunded / resolved'),
                        ),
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
