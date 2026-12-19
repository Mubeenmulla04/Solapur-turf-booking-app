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
import 'owner_dashboard_screen.dart';

final _ownerBookingsProvider =
    FutureProvider.autoDispose<List<_OwnerBookingItem>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res =
        await dio.get('/bookings/owner-bookings', queryParameters: {'limit': 50});
    final data = res.data is Map ? res.data['data'] : res.data;
    final list = (data is Map ? data['content'] ?? [] : data) as List;
    return list
        .map((j) => _OwnerBookingItem.fromJson(j as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class _OwnerBookingItem {
  final String bookingId;
  final String userFullName;
  final String bookingDate;
  final String startTime;
  final String endTime;
  final double totalAmount;
  final String bookingStatus;
  final String paymentStatus;
  final String paymentMethod;
  final String turfName;

  const _OwnerBookingItem({
    required this.bookingId,
    required this.userFullName,
    required this.bookingDate,
    required this.startTime,
    required this.endTime,
    required this.totalAmount,
    required this.bookingStatus,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.turfName,
  });

  bool get isLegacyOffline =>
      paymentMethod.toUpperCase() != 'FULL_ONLINE' &&
      paymentMethod.toUpperCase() != 'ONLINE';

  factory _OwnerBookingItem.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>? ?? {};
    final turf = j['turf'] as Map<String, dynamic>? ?? {};
    return _OwnerBookingItem(
      bookingId: j['booking_id'] as String? ?? j['bookingId'] as String? ?? '',
      userFullName:
          user['full_name'] as String? ?? user['fullName'] as String? ?? 'User',
      bookingDate:
          j['booking_date'] as String? ?? j['bookingDate'] as String? ?? '',
      startTime: j['start_time'] as String? ?? j['startTime'] as String? ?? '',
      endTime: j['end_time'] as String? ?? j['endTime'] as String? ?? '',
      totalAmount: double.tryParse(
              (j['final_amount'] ??
                      j['finalAmount'] ??
                      j['total_amount'] ??
                      j['totalAmount'] ??
                      0)
                  .toString()) ??
          0,
      bookingStatus: j['booking_status'] as String? ??
          j['bookingStatus'] as String? ??
          'PENDING',
      paymentStatus: j['payment_status'] as String? ??
          j['paymentStatus'] as String? ??
          'PENDING',
      paymentMethod: j['payment_method'] as String? ??
          j['paymentMethod'] as String? ??
          'FULL_ONLINE',
      turfName: j['turfName'] as String? ??
          turf['turf_name'] as String? ??
          turf['turfName'] as String? ??
          'Turf',
    );
  }
}

class OwnerBookingsScreen extends ConsumerStatefulWidget {
  const OwnerBookingsScreen({super.key});

  @override
  ConsumerState<OwnerBookingsScreen> createState() =>
      _OwnerBookingsScreenState();
}

class _OwnerBookingsScreenState extends ConsumerState<OwnerBookingsScreen> {
  String _statusFilter = 'ALL';

  static const _filters = [
    ('ALL', 'All'),
    ('CONFIRMED', 'Confirmed'),
    ('PENDING', 'Pending'),
    ('COMPLETED', 'Completed'),
    ('CANCELLED', 'Cancelled'),
  ];

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(_ownerBookingsProvider);
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: const Text('Bookings ledger'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: PopupMenuButton<String>(
                tooltip: 'Filter by status',
                icon: Icon(
                  Icons.filter_list_rounded,
                  color: _statusFilter == 'ALL' ? accent : AppColors.warning,
                ),
                onSelected: (val) {
                  HapticFeedback.selectionClick();
                  setState(() => _statusFilter = val);
                },
                itemBuilder: (_) => _filters
                    .map(
                      (f) => PopupMenuItem<String>(
                        value: f.$1,
                        child: Row(
                          children: [
                            if (_statusFilter == f.$1)
                              Icon(Icons.check_rounded, size: 16, color: accent)
                            else
                              const SizedBox(width: 16),
                            const Gap(8),
                            Text(f.$2),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
        body: bookingsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(_ownerBookingsProvider),
          ),
          data: (bookings) {
            final filtered = _statusFilter == 'ALL'
                ? bookings
                : bookings
                    .where((b) =>
                        b.bookingStatus.toUpperCase() == _statusFilter)
                    .toList();

            return Column(
              children: [
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: _filters.length,
                    separatorBuilder: (_, __) => const Gap(8),
                    itemBuilder: (_, i) {
                      final f = _filters[i];
                      final selected = _statusFilter == f.$1;
                      return ChoiceChip(
                        label: Text(f.$2),
                        selected: selected,
                        backgroundColor: cardSurface,
                        selectedColor: AppColors.accentSoft(context),
                        side: BorderSide(
                            color: selected ? accent : hairline),
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w500 : FontWeight.w400,
                          color: selected
                              ? accent
                              : AppColors.inkSecondary(context),
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _statusFilter = f.$1);
                        },
                      );
                    },
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: filtered.isEmpty
                      ? EmptyStateWidget(
                          icon: Icons.assignment_outlined,
                          title: _statusFilter == 'ALL'
                              ? 'No bookings active'
                              : 'No ${_statusFilter.toLowerCase()} bookings',
                          subtitle: _statusFilter == 'ALL'
                              ? 'Bookings for your turfs appear here.'
                              : 'Switch back to All to inspect other bookings.',
                          actionLabel:
                              _statusFilter == 'ALL' ? null : 'Show All',
                          onAction: _statusFilter == 'ALL'
                              ? null
                              : () => setState(() => _statusFilter = 'ALL'),
                        )
                      : RefreshIndicator(
                          onRefresh: () async =>
                              await ref.refresh(_ownerBookingsProvider.future),
                          color: accent,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 80),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Gap(12),
                            itemBuilder: (_, i) => _OwnerBookingCard(
                              key: ValueKey(filtered[i].bookingId),
                              item: filtered[i],
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OwnerBookingCard extends ConsumerWidget {
  final _OwnerBookingItem item;
  const _OwnerBookingCard({super.key, required this.item});

  Future<void> _cancelBooking(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final reasonCtrl = TextEditingController();
    final neg = AppColors.negative(context);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Cancel booking'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.turfName}\n${item.bookingDate} · ${item.startTime}–${item.endTime}',
                style: TextStyle(
                  fontSize: 13,
                  fontFeatures: kTabularNums,
                  color: AppColors.inkSecondary(dialogCtx),
                  height: 1.45,
                ),
              ),
              const Gap(16),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(hintText: 'Reason (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Keep Booking'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: neg,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Cancel Booking'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await ref.read(apiClientProvider).patch(
        '/bookings/${item.bookingId}/cancel',
        data: {
          'reason': reasonCtrl.text.trim().isNotEmpty
              ? reasonCtrl.text.trim()
              : 'Cancelled by owner',
        },
      );
      ref.invalidate(_ownerBookingsProvider);
      await ref.read(_ownerBookingsProvider.future);
      ref.invalidate(ownerStatsProvider);
      if (context.mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Booking cancelled'),
            backgroundColor: neg,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      var msg = 'Failed to cancel booking';
      if (e is DioException) {
        msg = e.response?.data?['message'] ?? e.message ?? msg;
      } else if (e is AppException) {
        msg = e.message;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: neg,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      reasonCtrl.dispose();
    }
  }

  Future<void> _collectPayment(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Collect legacy payment'),
        content: Text(
          'Confirm cash collection of ${AppFormatters.formatCurrency(item.totalAmount)} for this legacy booking.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.inkSecondary(dialogCtx),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Mark Paid'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiClientProvider).patch(
            '/bookings/${item.bookingId}/collect-payment',
          );
      ref.invalidate(_ownerBookingsProvider);
      await ref.read(_ownerBookingsProvider.future);
      ref.invalidate(ownerStatsProvider);
      if (context.mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Payment marked as collected'),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      var msg = 'Failed to collect payment';
      if (e is DioException) {
        msg = e.response?.data?['message'] ?? e.message ?? msg;
      } else if (e is AppException) {
        msg = e.message;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Color _statusColor(BuildContext context) {
    return switch (item.bookingStatus.toUpperCase()) {
      'CONFIRMED' => AppColors.positive(context),
      'COMPLETED' => AppColors.statusCompleted,
      'CANCELLED' => AppColors.negative(context),
      'IN_PROGRESS' => AppColors.accent(context),
      _ => AppColors.warning,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusCol = _statusColor(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final accent = AppColors.accent(context);
    final pos = AppColors.positive(context);
    final neg = AppColors.negative(context);
    final isPaid = item.paymentStatus.toUpperCase() == 'PAID';

    return Container(
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: statusCol.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                        ),
                        child: Icon(Icons.stadium_outlined,
                            size: 18, color: statusCol),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.turfName,
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 15,
                                color: inkPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'ID: ${item.bookingId.length > 8 ? item.bookingId.substring(0, 8) : item.bookingId}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                fontFeatures: kTabularNums,
                                color: inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(8),
                StatusChip(
                  label: AppFormatters.toTitleCase(item.bookingStatus),
                  color: statusCol,
                ),
              ],
            ),
          ),

          Divider(height: 1, color: hairline),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _DataRow(
                        Icons.calendar_today_outlined,
                        'Date',
                        _fmt(item.bookingDate),
                      ),
                    ),
                    Container(width: 1, height: 32, color: hairline),
                    const Gap(16),
                    Expanded(
                      child: _DataRow(
                        Icons.schedule_rounded,
                        'Time',
                        '${AppFormatters.formatTimeString(item.startTime)} - ${AppFormatters.formatTimeString(item.endTime)}',
                      ),
                    ),
                  ],
                ),
                const Gap(12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.raised(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.accentSoft(context),
                        child: Text(
                          item.userFullName.isNotEmpty
                              ? item.userFullName[0].toUpperCase()
                              : 'U',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: accent,
                          ),
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Text(
                          item.userFullName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: hairline),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Revenue',
                      style: TextStyle(fontSize: 12, color: inkSecondary),
                    ),
                    const Gap(4),
                    Text(
                      AppFormatters.formatCurrency(item.totalAmount),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        fontFeatures: kTabularNums,
                        color: inkPrimary,
                      ),
                    ),
                  ],
                ),
                StatusChip(
                  label: isPaid ? 'Paid' : 'Pending',
                  color: isPaid ? pos : AppColors.warning,
                ),
              ],
            ),
          ),

          if (item.bookingStatus.toUpperCase() != 'CANCELLED' &&
              item.bookingStatus.toUpperCase() != 'EXPIRED' &&
              item.bookingStatus.toUpperCase() != 'COMPLETED') ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _cancelBooking(context, ref),
                      icon: Icon(Icons.cancel_outlined, size: 16, color: neg),
                      label: Text('Cancel',
                          style: TextStyle(fontSize: 13, color: neg)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        side: BorderSide(color: neg.withValues(alpha: 0.45)),
                      ),
                    ),
                  ),
                  if (item.isLegacyOffline && !isPaid) ...[
                    const Gap(12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _collectPayment(context, ref),
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text('Collected',
                            style: TextStyle(fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else if (item.isLegacyOffline &&
              !isPaid &&
              item.bookingStatus.toUpperCase() != 'CANCELLED' &&
              item.bookingStatus.toUpperCase() != 'EXPIRED') ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: ElevatedButton.icon(
                onPressed: () => _collectPayment(context, ref),
                icon: const Icon(Icons.payments_outlined, size: 16),
                label:
                    const Text('Collect Payment', style: TextStyle(fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 40),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _fmt(String d) {
    try {
      return AppFormatters.formatDate(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }
}

class _DataRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DataRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.inkMuted(context)),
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
        const Gap(4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            fontFeatures: kTabularNums,
            color: AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}
