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
import '../../../payment/presentation/providers/cashfree_payment_provider.dart';
import 'owner_vendor_onboarding_screen.dart';

final _ownerSettlementsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/settlement/owner');
    final data = res.data is Map ? res.data['data'] : res.data;
    final list = data is List ? data : [];
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class OwnerSettlementScreen extends ConsumerWidget {
  const OwnerSettlementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settlementsAsync = ref.watch(_ownerSettlementsProvider);
    final accent = AppColors.accent(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Payout history')),
        body: settlementsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(_ownerSettlementsProvider),
          ),
          data: (list) => _SettlementBody(list: list, ref: ref),
        ),
      ),
    );
  }
}

class _SettlementBody extends StatelessWidget {
  final List<Map<String, dynamic>> list;
  final WidgetRef ref;
  const _SettlementBody({required this.list, required this.ref});

  @override
  Widget build(BuildContext context) {
    final totalEarned = list.fold<double>(
      0,
      (acc, s) =>
          acc + (double.tryParse((s['settlementAmount'] ?? 0).toString()) ?? 0),
    );
    final pending = list
        .where((s) => (s['status'] as String?)?.toUpperCase() == 'PENDING')
        .length;
    final processed = list.where((s) {
      final st = (s['status'] as String?)?.toUpperCase();
      return st == 'COMPLETED' || st == 'PROCESSED';
    }).length;

    final accent = AppColors.accent(context);
    final isDark = AppColors.isDark(context);
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.textPrimaryLight;
    final cardBorder =
        isDark ? AppColors.dividerDark : const Color(0xFF2B2E29);

    final earningsAsync = ref.watch(ownerEarningsProvider);

    return RefreshIndicator(
      color: accent,
      onRefresh: () async {
        ref.invalidate(_ownerSettlementsProvider);
        ref.invalidate(ownerEarningsProvider);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(AppRadii.panel),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total paid out',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondaryDark,
                          ),
                        ),
                        const Gap(8),
                        Text(
                          AppFormatters.formatCurrency(totalEarned),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w500,
                            fontFeatures: kTabularNums,
                            color: AppColors.textPrimaryDark,
                          ),
                        ),
                        const Gap(16),
                        Row(
                          children: [
                            _MiniChip('$processed processed'),
                            const Gap(8),
                            _MiniChip('$pending pending'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Gap(14),
                  earningsAsync.maybeWhen(
                    data: (e) {
                      final gross = double.tryParse(
                              (e['grossBookingAmount'] ?? 0).toString()) ??
                          0;
                      final comm = double.tryParse(
                              (e['totalCommissionDeducted'] ?? 0).toString()) ??
                          0;
                      final net = double.tryParse(
                              (e['netOwnerEarnings'] ?? 0).toString()) ??
                          0;
                      final vendor = e['vendorStatus'] as Map<String, dynamic>?;
                      final eligible = vendor?['eligibleForAutoSplit'] == true;
                      return Container(
                        width: double.infinity,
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
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Easy Split Revenue Summary',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkPrimary(context),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const OwnerVendorOnboardingScreen(),
                                    ),
                                  ),
                                  child: Text(eligible ? 'Manage KYC' : 'Setup Payouts'),
                                ),
                              ],
                            ),
                            Text(
                              'Gross ${AppFormatters.formatCurrency(gross)} • Commission ${AppFormatters.formatCurrency(comm)} • Net ${AppFormatters.formatCurrency(net)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontFeatures: kTabularNums,
                                color: AppColors.inkSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    orElse: () => Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const OwnerVendorOnboardingScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.verified_user_outlined, size: 16),
                        label: const Text('Configure Cashfree Easy Split'),
                      ),
                    ),
                  ),
                  const Gap(20),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Statement',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkPrimary(context),
                      ),
                    ),
                  ),
                  const Gap(12),
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateWidget(
                icon: Icons.account_balance_wallet_outlined,
                title: 'No settlements yet',
                subtitle: 'Platform and Easy Split payouts appear here.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 80),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OwnerSettlementCard(data: list[i]),
                  ),
                  childCount: list.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final String text;
  const _MiniChip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.tag),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontFeatures: kTabularNums,
          color: AppColors.textPrimaryDark,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _OwnerSettlementCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _OwnerSettlementCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final amount =
        double.tryParse((data['settlementAmount'] ?? 0).toString()) ?? 0;
    final commission =
        double.tryParse((data['commissionAmount'] ?? 0).toString()) ?? 0;
    final status = (data['status'] as String?)?.toUpperCase() ?? 'PENDING';
    final isProcessed = status == 'COMPLETED' || status == 'PROCESSED';
    final statusCol =
        isProcessed ? AppColors.positive(context) : AppColors.warning;
    final hairline = AppColors.hairline(context);

    var period = '';
    try {
      final start = data['periodStart']?.toString() ?? '';
      final end = data['periodEnd']?.toString() ?? '';
      if (start.isNotEmpty && end.isNotEmpty) {
        period =
            '${AppFormatters.formatDate(DateTime.parse(start))} – ${AppFormatters.formatDate(DateTime.parse(end))}';
      }
    } catch (_) {}

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: statusCol.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                  child: Icon(
                    isProcessed
                        ? Icons.check_circle_outline_rounded
                        : Icons.pending_outlined,
                    color: statusCol,
                    size: 18,
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isProcessed ? 'Payout processed' : 'Pending settlement',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkPrimary(context),
                        ),
                      ),
                      if (period.isNotEmpty) ...[
                        const Gap(4),
                        Text(
                          period,
                          style: TextStyle(
                            fontSize: 12,
                            fontFeatures: kTabularNums,
                            color: AppColors.inkSecondary(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                StatusChip(
                  label: isProcessed ? 'Paid' : 'Pending',
                  color: statusCol,
                ),
              ],
            ),
          ),
          Divider(height: 24, indent: 16, endIndent: 16, color: hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: _MoneyBlock(
                    'Your payout',
                    amount,
                    AppColors.positive(context),
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: _MoneyBlock(
                    'Platform fee',
                    commission,
                    AppColors.inkSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          if (data['bankReference'] != null &&
              data['bankReference'].toString().isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: AppColors.raised(context),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadii.card),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.receipt_long_outlined,
                      size: 14, color: AppColors.inkMuted(context)),
                  const Gap(8),
                  Text(
                    'Ref: ${data['bankReference']}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontFeatures: kTabularNums,
                      color: AppColors.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MoneyBlock extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  const _MoneyBlock(this.label, this.amount, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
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
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.inkSecondary(context),
            ),
          ),
          const Gap(4),
          Text(
            AppFormatters.formatCurrency(amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFeatures: kTabularNums,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
