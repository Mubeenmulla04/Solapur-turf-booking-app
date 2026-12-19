import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../payment/data/repositories/cashfree_payment_repository.dart';
import '../../../payment/presentation/providers/cashfree_payment_provider.dart';

class AdminCommissionPaymentsScreen extends ConsumerStatefulWidget {
  const AdminCommissionPaymentsScreen({super.key});

  @override
  ConsumerState<AdminCommissionPaymentsScreen> createState() =>
      _AdminCommissionPaymentsScreenState();
}

class _AdminCommissionPaymentsScreenState
    extends ConsumerState<AdminCommissionPaymentsScreen> {
  String _statusFilter = 'ALL';

  Future<void> _showUpdateCommissionDialog(double currentPct) async {
    final pctCtrl =
        TextEditingController(text: currentPct.toStringAsFixed(2));
    final notesCtrl = TextEditingController();
    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Global Commission (%)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pctCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Commission Percentage (0 - 50%)',
                hintText: 'e.g. 3.00',
              ),
            ),
            const Gap(12),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Audit Notes',
                hintText: 'Reason for commission change',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final pct = double.tryParse(pctCtrl.text.trim());
              if (pct == null || pct < 0 || pct > 50) {
                return;
              }
              await ref
                  .read(cashfreePaymentRepositoryProvider)
                  .updateGlobalCommission(
                    percentage: pct,
                    notes: notesCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Update Rate'),
          ),
        ],
      ),
    );
    pctCtrl.dispose();
    notesCtrl.dispose();
    if (updated == true && mounted) {
      ref.invalidate(adminCommissionSettingsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Global commission updated for future bookings.'),
          backgroundColor: AppColors.positive(context),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(adminCommissionSettingsProvider);
    final paymentsAsync = ref.watch(adminPaymentsOverviewProvider);
    final vendorsAsync = ref.watch(adminVendorsOverviewProvider);
    final commissionsAsync = ref.watch(adminCommissionsListProvider);
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: const Text('Cashfree Payments & Commission'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin/dashboard');
            }
          },
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: hairline),
        ),
      ),
      body: RefreshIndicator(
        color: accent,
        onRefresh: () async {
          ref.invalidate(adminCommissionSettingsProvider);
          ref.invalidate(adminPaymentsOverviewProvider);
          ref.invalidate(adminVendorsOverviewProvider);
          ref.invalidate(adminCommissionsListProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            settingsAsync.when(
              loading: () => const AppLoadingIndicator(),
              error: (_, __) => AppErrorWidget(
                message: 'Could not load commission settings.',
                onRetry: () => ref.invalidate(adminCommissionSettingsProvider),
              ),
              data: (cfg) {
                final globalPct = double.tryParse(
                        (cfg['globalCommissionPercentage'] ?? 3).toString()) ??
                    3.0;
                final overrides =
                    (cfg['ownerOverrides'] as List<dynamic>? ?? []);
                return Container(
                  padding: const EdgeInsets.all(18),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Platform Commission Rate',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.inkSecondary(context),
                                  ),
                                ),
                                const Gap(4),
                                Text(
                                  '${globalPct.toStringAsFixed(2)}% default',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: kTabularNums,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _showUpdateCommissionDialog(globalPct),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Change'),
                          ),
                        ],
                      ),
                      const Gap(8),
                      Text(
                        'Applies only to new future orders; existing historical bookings preserve their snapshot commission.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted(context),
                        ),
                      ),
                      if (overrides.isNotEmpty) ...[
                        const Gap(12),
                        Divider(height: 1, color: hairline),
                        const Gap(10),
                        Text(
                          'Owner Custom Commission Overrides (${overrides.length})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.inkPrimary(context),
                          ),
                        ),
                        const Gap(6),
                        ...overrides.map((raw) {
                          final o = Map<String, dynamic>.from(raw as Map);
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    (o['businessName'] ?? o['ownerId'] ?? '')
                                        .toString(),
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.inkPrimary(context),
                                    ),
                                  ),
                                ),
                                Text(
                                  '${o['commissionPercentage']}%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: kTabularNums,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                );
              },
            ),
            const Gap(20),
            commissionsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (records) {
                final totalGross = records.fold<double>(
                  0,
                  (sum, r) =>
                      sum +
                      (double.tryParse((r['totalAmount'] ?? 0).toString()) ?? 0),
                );
                final totalComm = records.fold<double>(
                  0,
                  (sum, r) =>
                      sum +
                      (double.tryParse((r['commissionAmount'] ?? 0).toString()) ??
                          0),
                );
                final totalOwner = records.fold<double>(
                  0,
                  (sum, r) =>
                      sum +
                      (double.tryParse((r['ownerAmount'] ?? 0).toString()) ?? 0),
                );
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
                      Text(
                        'Commission & Split Totals',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkPrimary(context),
                        ),
                      ),
                      const Gap(12),
                      Row(
                        children: [
                          Expanded(
                            child: _StatMini(
                              label: 'Gross Booking',
                              value: AppFormatters.formatCurrency(totalGross),
                            ),
                          ),
                          Expanded(
                            child: _StatMini(
                              label: 'Platform Fee',
                              value: AppFormatters.formatCurrency(totalComm),
                            ),
                          ),
                          Expanded(
                            child: _StatMini(
                              label: 'Owner Share',
                              value: AppFormatters.formatCurrency(totalOwner),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const Gap(20),
            Text(
              'Easy Split Vendor Accounts',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(10),
            vendorsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Text('Unable to load vendor accounts'),
              data: (vendors) {
                if (vendors.isEmpty) {
                  return Text(
                    'No turf owners onboarded on Cashfree Easy Split yet.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.inkSecondary(context),
                    ),
                  );
                }
                return Column(
                  children: vendors.map((v) {
                    final eligible = v['eligibleForAutoSplit'] == true;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface(context),
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: hairline),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (v['businessName'] ?? 'Owner').toString(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.inkPrimary(context),
                                  ),
                                ),
                                const Gap(3),
                                Text(
                                  '${v['providerVendorId'] ?? ''} • KYC: ${v['kycStatus'] ?? 'PENDING'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.inkSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: (eligible
                                      ? AppColors.positive(context)
                                      : AppColors.warning)
                                  .withValues(alpha: 0.12),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.tag),
                            ),
                            child: Text(
                              eligible ? 'ELIGIBLE' : (v['onboardingStatus'] ?? 'PENDING').toString(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: eligible
                                    ? AppColors.positive(context)
                                    : AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const Gap(20),
            Text(
              'Payment Orders',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['ALL', 'SUCCESS', 'PENDING', 'FAILED', 'CANCELLED']
                    .map((status) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(status),
                            selected: _statusFilter == status,
                            onSelected: (_) =>
                                setState(() => _statusFilter = status),
                          ),
                        ))
                    .toList(),
              ),
            ),
            const Gap(10),
            paymentsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Text('Unable to load payment orders'),
              data: (orders) {
                final filtered = _statusFilter == 'ALL'
                    ? orders
                    : orders
                        .where((o) =>
                            (o['paymentStatus'] ?? '')
                                .toString()
                                .toUpperCase() ==
                            _statusFilter)
                        .toList();
                if (filtered.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.payments_outlined,
                    title: 'No matching Cashfree orders',
                  );
                }
                return Column(
                  children: filtered.map((o) {
                    final st = (o['paymentStatus'] ?? '').toString().toUpperCase();
                    final amt = double.tryParse((o['amount'] ?? 0).toString()) ?? 0;
                    final stCol = switch (st) {
                      'SUCCESS' => AppColors.positive(context),
                      'FAILED' || 'CANCELLED' => AppColors.negative(context),
                      _ => AppColors.warning,
                    };
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface(context),
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: hairline),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (o['orderId'] ?? '').toString(),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: kTabularNums,
                                    color: AppColors.inkPrimary(context),
                                  ),
                                ),
                                const Gap(3),
                                Text(
                                  'Split: ${o['splitStatus'] ?? 'N/A'} • Comm: ${o['commissionAmount'] ?? 0}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.inkSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppFormatters.formatCurrency(amt),
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: kTabularNums,
                                  color: AppColors.inkPrimary(context),
                                ),
                              ),
                              const Gap(4),
                              Text(
                                st,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: stCol,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  final String label;
  final String value;
  const _StatMini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: AppColors.inkSecondary(context)),
        ),
        const Gap(3),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFeatures: kTabularNums,
            color: AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}
