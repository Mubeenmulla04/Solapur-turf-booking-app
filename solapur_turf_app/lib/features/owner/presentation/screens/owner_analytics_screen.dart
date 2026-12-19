import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

final _ownerAnalyticsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/bookings/owner-analytics');
    return res.data['data'] as Map<String, dynamic>;
  } on DioException catch (e) {
    throw Exception('Failed to load analytics: ${e.message}');
  }
});

class OwnerAnalyticsScreen extends ConsumerWidget {
  const OwnerAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(_ownerAnalyticsProvider);
    final accent = AppColors.accent(context);
    final pos = AppColors.positive(context);
    final neg = AppColors.negative(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: const Text('Revenue analytics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: () => ref.invalidate(_ownerAnalyticsProvider),
          ),
        ],
      ),
      body: analyticsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
        ),
        error: (_, __) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded, size: 36, color: neg),
              const Gap(12),
              const Text('Failed to load analytics'),
              const Gap(8),
              TextButton(
                onPressed: () => ref.invalidate(_ownerAnalyticsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (data) {
          final heatmap =
              (data['heatmap'] as List?)?.cast<Map<String, dynamic>>() ?? [];
          final topSlots =
              (data['topSlots'] as List?)?.cast<Map<String, dynamic>>() ?? [];
          final popularSports =
              (data['popularSports'] as List?)?.cast<Map<String, dynamic>>() ??
                  [];
          final totalBookings = data['totalBookings'] ?? 0;
          final totalRevenue =
              double.tryParse(data['totalRevenue'].toString()) ?? 0;

          double maxBookings = heatmap.fold(
            0.0,
            (m, e) =>
                (_parseNum(e['bookings']) > m ? _parseNum(e['bookings']) : m),
          );
          if (maxBookings == 0) maxBookings = 1;

          return RefreshIndicator(
            color: accent,
            onRefresh: () async => ref.invalidate(_ownerAnalyticsProvider),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _KpiCard(
                          label: 'Total bookings',
                          value: totalBookings.toString(),
                          icon: Icons.confirmation_num_outlined,
                          color: accent,
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: _KpiCard(
                          label: 'Total revenue',
                          value: AppFormatters.formatCurrency(totalRevenue),
                          icon: Icons.currency_rupee_rounded,
                          color: pos,
                        ),
                      ),
                    ],
                  ),
                  const Gap(28),
                  const _SectionLabel('Booking volume — last 7 days'),
                  const Gap(12),
                  _HeatmapChart(heatmap: heatmap, maxBookings: maxBookings),
                  const Gap(28),
                  const _SectionLabel('Top performing slots'),
                  const Gap(12),
                  topSlots.isEmpty
                      ? const _EmptyCard('No slot data yet')
                      : Container(
                          decoration: BoxDecoration(
                            color: cardSurface,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(color: hairline),
                          ),
                          child: Column(
                            children: topSlots.asMap().entries.map((entry) {
                              final i = entry.key;
                              final slot = entry.value;
                              final count =
                                  _parseNum(slot['bookings']).toInt();
                              final max =
                                  (_parseNum(topSlots.first['bookings']))
                                      .toInt()
                                      .toDouble();
                              return Column(
                                children: [
                                  if (i > 0)
                                    Divider(height: 1, color: hairline),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 12),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 24,
                                          child: Text(
                                            '${i + 1}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              fontFeatures: kTabularNums,
                                              color: accent,
                                            ),
                                          ),
                                        ),
                                        const Gap(8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                slot['slot']?.toString() ?? '',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  fontFeatures: kTabularNums,
                                                  color: AppColors.inkPrimary(
                                                      context),
                                                ),
                                              ),
                                              const Gap(6),
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value:
                                                      max > 0 ? count / max : 0,
                                                  backgroundColor:
                                                      AppColors.raised(context),
                                                  valueColor:
                                                      AlwaysStoppedAnimation(
                                                          accent),
                                                  minHeight: 4,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Gap(12),
                                        Text(
                                          '$count',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: kTabularNums,
                                            color: AppColors.inkPrimary(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                  const Gap(28),
                  const _SectionLabel('Bookings by sport'),
                  const Gap(12),
                  popularSports.isEmpty
                      ? const _EmptyCard('No sport data yet')
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: popularSports.map((s) {
                            final sport = s['sport']?.toString() ?? '';
                            final count = _parseNum(s['bookings']).toInt();
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: cardSurface,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.control),
                                border: Border.all(color: hairline),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    sport,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.inkPrimary(context),
                                    ),
                                  ),
                                  const Gap(8),
                                  Text(
                                    '$count',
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
                          }).toList(),
                        ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  double _parseNum(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }
}

class _HeatmapChart extends StatelessWidget {
  final List<Map<String, dynamic>> heatmap;
  final double maxBookings;
  const _HeatmapChart({required this.heatmap, required this.maxBookings});

  double _parseNum(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final neutralBar = AppColors.isDark(context)
        ? AppColors.dividerDark
        : const Color(0xFFD5DBD2);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: heatmap.map((day) {
                final bookings = _parseNum(day['bookings']);
                final ratio = maxBookings > 0 ? bookings / maxBookings : 0.0;
                final isHighest = bookings == maxBookings && bookings > 0;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (bookings > 0) ...[
                          Text(
                            bookings.toInt().toString(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              fontFeatures: kTabularNums,
                              color: isHighest
                                  ? accent
                                  : AppColors.inkSecondary(context),
                            ),
                          ),
                          const Gap(4),
                        ],
                        AnimatedContainer(
                          duration: AppMotion.enter,
                          curve: AppMotion.curve,
                          height: (140 * ratio).clamp(4.0, 140.0),
                          decoration: BoxDecoration(
                            color: isHighest ? accent : neutralBar,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                        const Gap(8),
                        Text(
                          day['label']?.toString() ?? '',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isHighest ? FontWeight.w500 : FontWeight.w400,
                            fontFeatures: kTabularNums,
                            color: isHighest
                                ? accent
                                : AppColors.inkMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const Gap(12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.raised(context),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Row(
              children: [
                Icon(Icons.insights_rounded, color: accent, size: 16),
                const Gap(8),
                Expanded(
                  child: Text(
                    heatmap.isEmpty
                        ? 'No booking traffic recorded yet.'
                        : 'Peak day is highlighted in accent.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSecondary(context),
                    ),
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

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.inkPrimary(context),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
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
          Icon(icon, color: AppColors.inkMuted(context), size: 18),
          const Gap(12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              fontFeatures: kTabularNums,
              color: color,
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

class _EmptyCard extends StatelessWidget {
  final String message;
  const _EmptyCard(this.message);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.inkSecondary(context)),
      ),
    );
  }
}
