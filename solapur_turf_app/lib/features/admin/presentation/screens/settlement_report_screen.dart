import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';

final _settlementProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/settlement/pending');
    final list = (res.data is Map ? res.data['data'] : res.data) as List;
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class SettlementReportScreen extends ConsumerWidget {
  const SettlementReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settlementsAsync = ref.watch(_settlementProvider);
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: SafeArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverAppBar(
                backgroundColor: AppColors.canvas(context),
                elevation: 0,
                scrolledUnderElevation: 0,
                pinned: true,
                expandedHeight: 104,
                iconTheme:
                    IconThemeData(color: AppColors.inkPrimary(context)),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: EdgeInsetsDirectional.only(
                    start: canPop ? 56 : 20,
                    end: 20,
                    bottom: 16,
                  ),
                  title: Text(
                    'Payout Settlement',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: IconButton(
                      tooltip: 'Generate settlements',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface(context),
                        side: BorderSide(color: AppColors.hairline(context)),
                      ),
                      icon: Icon(
                        Icons.playlist_add_check_rounded,
                        size: 20,
                        color: AppColors.accent(context),
                      ),
                      onPressed: () async {
                        try {
                          await ref
                              .read(apiClientProvider)
                              .post('/settlement/generate');
                          ref.invalidate(_settlementProvider);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                    'Settlement generation checked for unsettled bookings'),
                                backgroundColor: AppColors.positive(context),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: AppColors.negative(context),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
            body: settlementsAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                    color: AppColors.accent(context)),
              ),
              error: (e, _) => AppErrorWidget(
                message: e is Failure ? e.userMessage : e.toString(),
                onRetry: () => ref.invalidate(_settlementProvider),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyStateWidget(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'No pending settlements',
                      subtitle: 'All owner payouts are up to date.',
                    )
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(_settlementProvider),
                      color: AppColors.accent(context),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Gap(12),
                        itemBuilder: (context, i) => _SettlementCard(
                          data: list[i],
                          onProcess: () =>
                              _processSettlement(context, ref, list[i]),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _processSettlement(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> settlement,
  ) async {
    HapticFeedback.lightImpact();
    final txnCtrl = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.panel),
          ),
          backgroundColor: AppColors.cardSurface(dialogContext),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(dialogContext),
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      child: Icon(
                        Icons.security_rounded,
                        size: 20,
                        color: AppColors.accent(dialogContext),
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: Text(
                        'Process settlement',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkPrimary(dialogContext),
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total transfer',
                      style: TextStyle(
                        color: AppColors.inkSecondary(dialogContext),
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      AppFormatters.formatCurrency(
                        double.tryParse((settlement['settlementAmount'] ??
                                    settlement['amount'] ??
                                    0)
                                .toString()) ??
                            0,
                      ),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkPrimary(dialogContext),
                        fontFeatures: kTabularNums,
                      ),
                    ),
                  ],
                ),
                const Gap(20),
                TextField(
                  controller: txnCtrl,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(dialogContext),
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Bank transaction UTR / ID',
                  ),
                ),
                const Gap(24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                          ),
                          side: BorderSide(
                              color: AppColors.hairline(dialogContext)),
                        ),
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: AppColors.inkPrimary(dialogContext),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent(dialogContext),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text(
                          'Authorize',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      if (confirmed != true) return;

      final id = (settlement['id'] ??
              settlement['settlementId'] ??
              settlement['settlement_id'] ??
              '')
          .toString();
      await ref.read(apiClientProvider).post(
        '/settlement/$id/mark-processed',
        data: {'bankTransactionId': txnCtrl.text.trim()},
      );
      ref.invalidate(_settlementProvider);

      if (context.mounted) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Settlement marked as processed'),
            backgroundColor: AppColors.positive(context),
          ),
        );
      }
    } on DioException catch (e) {
      if (context.mounted) {
        HapticFeedback.vibrate();
        final appEx = AppException.fromDioException(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(appEx.message),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    } on AppException catch (e) {
      if (context.mounted) {
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    } finally {
      txnCtrl.dispose();
    }
  }
}

class _SettlementCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onProcess;

  const _SettlementCard({required this.data, required this.onProcess});

  @override
  Widget build(BuildContext context) {
    final owner = data['turf_owner'] as Map<String, dynamic>? ??
        data['turfOwner'] as Map<String, dynamic>? ??
        {};
    final ownerName = (owner['user'] as Map?)?['full_name'] as String? ??
        (owner['user'] as Map?)?['fullName'] as String? ??
        'Owner';
    final amount =
        double.tryParse((data['settlementAmount'] ?? data['amount'] ?? 0).toString()) ??
            0;
    final commission = double.tryParse(
            (data['commission_amount'] ?? data['commissionAmount'] ?? 0)
                .toString()) ??
        0;
    final status = data['status'] as String? ?? 'PENDING';
    final isProcessed = status.toUpperCase() == 'COMPLETED' ||
        status.toUpperCase() == 'PROCESSED';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                  child: Icon(
                    Icons.account_balance_outlined,
                    size: 18,
                    color: AppColors.accent(context),
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ownerName,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                          color: AppColors.inkPrimary(context),
                        ),
                      ),
                      const Gap(2),
                      Text(
                        'Turf owner payout',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  label: AppFormatters.toTitleCase(status),
                  color: isProcessed
                      ? AppColors.positive(context)
                      : AppColors.warning,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.hairline(context)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.raised(context),
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      border: Border.all(color: AppColors.hairline(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Net payout',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.inkSecondary(context),
                          ),
                        ),
                        const Gap(4),
                        Text(
                          AppFormatters.formatCurrency(amount),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent(context),
                            fontFeatures: kTabularNums,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.raised(context),
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      border: Border.all(color: AppColors.hairline(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Platform fee',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.inkSecondary(context),
                          ),
                        ),
                        const Gap(4),
                        Text(
                          AppFormatters.formatCurrency(commission),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: AppColors.inkPrimary(context),
                            fontFeatures: kTabularNums,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!isProcessed)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onProcess,
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: const Text('Record payout'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent(context),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
