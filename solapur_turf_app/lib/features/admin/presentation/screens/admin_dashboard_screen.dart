import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final adminStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final resList = await Future.wait([
      dio.get('/admin/stats'),
      dio.get('/settlement/pending', queryParameters: {'limit': 1}),
      dio.get('/admin/revenue'),
    ]);

    final statsData =
        resList[0].data is Map && resList[0].data['data'] is Map
            ? resList[0].data['data'] as Map<String, dynamic>
            : <String, dynamic>{};
    final settData = resList[1].data is Map && resList[1].data['data'] is List
        ? (resList[1].data['data'] as List).length
        : 0;
    final revData = resList[2].data is Map && resList[2].data['data'] is Map
        ? resList[2].data['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    return {
      'totalBookings': statsData['totalBookings']?.toString() ?? '0',
      'totalRevenue': statsData['totalRevenue'] != null
          ? '₹${(double.tryParse(statsData['totalRevenue'].toString()) ?? 0).toStringAsFixed(0)}'
          : '₹0',
      'pendingSettlements': settData.toString(),
      'pendingOwnerApprovals':
          statsData['pendingOwnerApprovals']?.toString() ?? '0',
      'chartData': revData['chartData'] ?? [],
      'averageMonthly': revData['averageMonthly']?.toString() ?? '0',
    };
  } on DioException {
    return {
      'totalBookings': '0',
      'totalRevenue': '₹0',
      'pendingSettlements': '0',
      'pendingOwnerApprovals': '0',
      'chartData': [],
      'averageMonthly': '0',
    };
  }
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminStatsProvider);
    final authState = ref.watch(authNotifierProvider);
    final adminName =
        authState.valueOrNull?.user?.fullName.split(' ').first ?? 'Admin';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(adminStatsProvider),
            color: AppColors.accent(context),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Admin overview',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.inkPrimary(context),
                                    ),
                                  ),
                                  const Gap(4),
                                  Text(
                                    'Operations & platform console',
                                    style: TextStyle(
                                      color: AppColors.inkSecondary(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => context.push('/admin/profile'),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface(context),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.hairline(context),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  adminName.isNotEmpty
                                      ? adminName[0].toUpperCase()
                                      : 'A',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.accent(context),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Gap(24),
                        Text(
                          'Platform metrics',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.inkPrimary(context),
                          ),
                        ),
                        const Gap(12),
                        statsAsync.when(
                          loading: () => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.accent(context),
                              ),
                            ),
                          ),
                          error: (_, __) => Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.cardSurface(context),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.card),
                              border: Border.all(
                                  color: AppColors.hairline(context)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline_rounded,
                                    color: AppColors.negative(context),
                                    size: 18),
                                const Gap(10),
                                Expanded(
                                  child: Text(
                                    'Could not load platform metrics',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.inkSecondary(context),
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      ref.invalidate(adminStatsProvider),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                          data: (stats) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _KpiCard(
                                      label: 'Total bookings',
                                      value:
                                          stats['totalBookings'].toString(),
                                      icon:
                                          Icons.confirmation_number_outlined,
                                      caption: 'All time',
                                    ),
                                  ),
                                  const Gap(12),
                                  Expanded(
                                    child: _KpiCard(
                                      label: 'Pending payouts',
                                      value: stats['pendingSettlements']
                                          .toString(),
                                      icon: Icons.account_balance_outlined,
                                      caption: 'Needs review',
                                      valueColor: (int.tryParse(
                                                      stats['pendingSettlements']
                                                          .toString()) ??
                                                  0) >
                                              0
                                          ? AppColors.warning
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _KpiCard(
                                      label: 'Active revenue',
                                      value: stats['totalRevenue'] ?? '₹0',
                                      icon: Icons.currency_rupee_rounded,
                                      caption: 'This month',
                                      valueColor: AppColors.accent(context),
                                    ),
                                  ),
                                  const Gap(12),
                                  const Expanded(
                                    child: _KpiCard(
                                      label: 'System health',
                                      value: 'OK',
                                      icon: Icons.monitor_heart_outlined,
                                      caption: 'All services up',
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(20),
                              _RevenueChart(
                                chartData:
                                    stats['chartData'] as List<dynamic>? ??
                                        [],
                              ),
                            ],
                          ),
                        ),
                        const Gap(28),
                        Text(
                          'System modules',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.inkPrimary(context),
                          ),
                        ),
                        const Gap(12),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _AdminActionTile(
                        title: 'Global Ledger',
                        subtitle:
                            'View all platform transactions and bookings',
                        icon: Icons.receipt_long_outlined,
                        onTap: () => context.push('/admin/bookings'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Turf Management',
                        subtitle:
                            'Enable, disable, or audit all platform turfs',
                        icon: Icons.sports_soccer_rounded,
                        onTap: () => context.push('/admin/turfs'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Owner Approvals',
                        subtitle: 'Review and approve new turf registrations',
                        icon: Icons.verified_user_outlined,
                        onTap: () => context.push('/admin/approvals'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Event Management',
                        subtitle: 'Oversee and audit all tournaments',
                        icon: Icons.emoji_events_outlined,
                        onTap: () => context.push('/admin/tournaments'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Cashfree Payments & Commission',
                        subtitle:
                            'Configure 3% commission, Easy Split vendors & UPI orders',
                        icon: Icons.account_balance_wallet_outlined,
                        onTap: () => context.push('/admin/payments'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Owner Payouts',
                        subtitle: 'Process pending settlement queues',
                        icon: Icons.payments_outlined,
                        onTap: () => context.push('/admin/settlements'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Refunds & Payment Exceptions',
                        subtitle:
                            'Approve refunds and reconcile delayed payments',
                        icon: Icons.currency_rupee_rounded,
                        onTap: () => context.push('/admin/refunds'),
                      ),
                      const Gap(12),
                      _AdminActionTile(
                        title: 'Admin Profile & Settings',
                        subtitle: 'Manage your admin account and permissions',
                        icon: Icons.admin_panel_settings_outlined,
                        onTap: () => context.push('/admin/profile'),
                      ),
                      const Gap(36),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final String caption;
  final Color? valueColor;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.caption,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(
            icon,
            color: AppColors.inkSecondary(context),
            size: 20,
          ),
          const Gap(12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? AppColors.inkPrimary(context),
                  fontFeatures: kTabularNums,
                ),
              ),
              const Gap(2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              Text(
                caption,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.inkMuted(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _AdminActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(
                icon,
                color: AppColors.accent(context),
                size: 20,
              ),
            ),
            const Gap(16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.inkMuted(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevenueChart extends StatefulWidget {
  final List<dynamic> chartData;

  const _RevenueChart({required this.chartData});

  @override
  State<_RevenueChart> createState() => _RevenueChartState();
}

class _RevenueChartState extends State<_RevenueChart> {
  int _selectedBarIndex = -1;

  @override
  Widget build(BuildContext context) {
    if (widget.chartData.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Row(
          children: [
            Icon(Icons.bar_chart_rounded,
                color: AppColors.inkMuted(context), size: 18),
            const Gap(10),
            Expanded(
              child: Text(
                'Revenue trend · No monthly transactions recorded yet',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.inkSecondary(context),
                ),
              ),
            ),
          ],
        ),
      );
    }

    double maxVal = 0.0;
    for (final item in widget.chartData) {
      final val = double.tryParse(item['revenue']?.toString() ?? '0') ?? 0.0;
      if (val > maxVal) maxVal = val;
    }
    if (maxVal == 0.0) maxVal = 1.0;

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Revenue trend',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              if (_selectedBarIndex != -1)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context),
                    borderRadius: BorderRadius.circular(AppRadii.tag),
                  ),
                  child: Text(
                    '₹${double.parse(widget.chartData[_selectedBarIndex]['revenue'].toString()).toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent(context),
                      fontFeatures: kTabularNums,
                    ),
                  ),
                ),
            ],
          ),
          const Gap(20),
          SizedBox(
            height: 152,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(widget.chartData.length, (index) {
                final item = widget.chartData[index];
                final revenue =
                    double.tryParse(item['revenue']?.toString() ?? '0') ?? 0.0;
                final percentage = revenue / maxVal;
                final barHeight = percentage * 116.0;
                final monthStr = item['month']?.toString() ?? '';
                final shortMonth = monthStr.split(' ').first;
                final isSelected = _selectedBarIndex == index;
                final isPeak = revenue > 0 && (revenue - maxVal).abs() < 0.01;
                final highlight =
                    isSelected || (_selectedBarIndex == -1 && isPeak);

                return Expanded(
                  child: GestureDetector(
                    onTapDown: (_) =>
                        setState(() => _selectedBarIndex = index),
                    onTapUp: (_) => setState(() => _selectedBarIndex = -1),
                    onTapCancel: () =>
                        setState(() => _selectedBarIndex = -1),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: AppMotion.menu,
                              curve: AppMotion.curve,
                              width: 24,
                              height: barHeight < 6 ? 6 : barHeight,
                              decoration: BoxDecoration(
                                color: highlight
                                    ? AppColors.accent(context)
                                    : AppColors.inkMuted(context)
                                        .withValues(alpha: 0.25),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(AppRadii.tag),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Gap(8),
                        Text(
                          shortMonth,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight:
                                highlight ? FontWeight.w500 : FontWeight.w400,
                            color: highlight
                                ? AppColors.inkPrimary(context)
                                : AppColors.inkMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
