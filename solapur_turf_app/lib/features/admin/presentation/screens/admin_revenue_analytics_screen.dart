import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/admin_providers.dart';

class AdminRevenueAnalyticsScreen extends ConsumerWidget {
  const AdminRevenueAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final revenueAsync = ref.watch(adminRevenueProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: Text(
          'Revenue Analytics',
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 18,
            color: AppColors.inkPrimary(context),
          ),
        ),
        backgroundColor: AppColors.canvas(context),
        foregroundColor: AppColors.inkPrimary(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline(context)),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh analytics',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: () => ref.invalidate(adminRevenueProvider),
          ),
        ],
      ),
      body: revenueAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: AppColors.accent(context)),
        ),
        error: (_, __) => AppErrorWidget(
          message: 'Failed to load revenue analytics.',
          onRetry: () => ref.invalidate(adminRevenueProvider),
        ),
        data: (data) {
          final chartData =
              (data['chartData'] as List?)?.cast<Map<String, dynamic>>() ?? [];
          final totalRevenue = _parseNum(data['totalRevenue']);
          final avgMonthly = _parseNum(data['averageMonthly']);

          double maxVal = chartData.fold(
            0.0,
            (m, e) => _parseNum(e['revenue']) > m ? _parseNum(e['revenue']) : m,
          );
          if (maxVal <= 0) maxVal = 1;

          return RefreshIndicator(
            color: AppColors.accent(context),
            onRefresh: () async => ref.invalidate(adminRevenueProvider),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _KpiBox(
                          label: 'Total revenue',
                          value: '₹${_formatNum(totalRevenue)}',
                          icon: Icons.currency_rupee_rounded,
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: _KpiBox(
                          label: 'Monthly average',
                          value: '₹${_formatNum(avgMonthly)}',
                          icon: Icons.show_chart_rounded,
                        ),
                      ),
                    ],
                  ),
                  const Gap(24),
                  Text(
                    'Monthly revenue',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(12),
                  if (chartData.isEmpty)
                    _EmptyChart()
                  else
                    _BarChart(chartData: chartData, maxVal: maxVal),
                  const Gap(24),
                  Text(
                    'Month-by-month breakdown',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(12),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: AppColors.hairline(context)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.raised(context),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(AppRadii.card),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Month',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 12,
                                    color: AppColors.inkSecondary(context),
                                  ),
                                ),
                              ),
                              Text(
                                'Revenue',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 12,
                                  color: AppColors.inkSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ...chartData.asMap().entries.map((entry) {
                          final i = entry.key;
                          final row = entry.value;
                          final rev = _parseNum(row['revenue']);
                          return Column(
                            children: [
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  color: AppColors.hairline(context),
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        row['month']?.toString() ?? '',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                          color: AppColors.inkPrimary(context),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '₹${_formatNum(rev)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        color: rev > 0
                                            ? AppColors.accent(context)
                                            : AppColors.inkMuted(context),
                                        fontFeatures: kTabularNums,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  double _parseNum(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0;
  }

  String _formatNum(double val) {
    if (val >= 100000) return '${(val / 100000).toStringAsFixed(1)}L';
    if (val >= 1000) return '${(val / 1000).toStringAsFixed(1)}K';
    return val.toStringAsFixed(0);
  }
}

class _BarChart extends StatelessWidget {
  final List<Map<String, dynamic>> chartData;
  final double maxVal;
  const _BarChart({required this.chartData, required this.maxVal});

  double _parseNum(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 204,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: chartData.map((entry) {
          final rev = _parseNum(entry['revenue']);
          final heightRatio = maxVal > 0 ? (rev / maxVal) : 0.0;
          final month = (entry['month'] as String? ?? '').split(' ').first;
          final isPeak = rev > 0 && (rev - maxVal).abs() < 0.01;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (rev > 0)
                    Text(
                      '₹${rev >= 1000 ? '${(rev / 1000).toStringAsFixed(0)}K' : rev.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: isPeak
                            ? AppColors.accent(context)
                            : AppColors.inkMuted(context),
                        fontFeatures: kTabularNums,
                      ),
                    ),
                  const Gap(4),
                  AnimatedContainer(
                    duration: AppMotion.enter,
                    curve: AppMotion.curve,
                    height: (132 * heightRatio).clamp(4.0, 132.0),
                    decoration: BoxDecoration(
                      color: isPeak
                          ? AppColors.accent(context)
                          : AppColors.inkMuted(context).withValues(alpha: 0.25),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadii.tag),
                      ),
                    ),
                  ),
                  const Gap(8),
                  Text(
                    month,
                    style: TextStyle(
                      fontSize: 10,
                      color: isPeak
                          ? AppColors.inkPrimary(context)
                          : AppColors.inkMuted(context),
                      fontWeight: isPeak ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bar_chart_rounded,
              size: 36,
              color: AppColors.inkMuted(context),
            ),
            const Gap(8),
            Text(
              'No revenue data yet',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _KpiBox({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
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
          Icon(icon, color: AppColors.accent(context), size: 20),
          const Gap(12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: AppColors.inkPrimary(context),
              fontFeatures: kTabularNums,
            ),
          ),
          const Gap(4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.inkSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
