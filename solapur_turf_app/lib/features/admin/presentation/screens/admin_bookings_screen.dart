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

final _adminBookingsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/bookings', queryParameters: {'limit': 50});
    final pageData = res.data is Map ? res.data['data'] : null;
    final list = (pageData is Map && pageData.containsKey('content'))
        ? pageData['content'] as List
        : [];
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class AdminBookingsScreen extends ConsumerStatefulWidget {
  const AdminBookingsScreen({super.key});

  @override
  ConsumerState<AdminBookingsScreen> createState() =>
      _AdminBookingsScreenState();
}

class _AdminBookingsScreenState extends ConsumerState<AdminBookingsScreen> {
  bool _showSearch = false;
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(_adminBookingsProvider);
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
                    'Global Ledger',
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
                      tooltip: _showSearch ? 'Close search' : 'Search ledger',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface(context),
                        side: BorderSide(color: AppColors.hairline(context)),
                      ),
                      icon: Icon(
                        _showSearch
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        size: 20,
                        color: AppColors.inkPrimary(context),
                      ),
                      onPressed: () {
                        setState(() {
                          _showSearch = !_showSearch;
                          if (!_showSearch) {
                            _searchCtrl.clear();
                            _query = '';
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),
              if (_showSearch)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.inkPrimary(context),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search turf, customer, ID, or status',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        filled: true,
                        fillColor: AppColors.cardSurface(context),
                      ),
                    ),
                  ),
                ),
            ],
            body: bookingsAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                    color: AppColors.accent(context)),
              ),
              error: (e, _) => AppErrorWidget(
                message: e is Failure ? e.userMessage : e.toString(),
                onRetry: () => ref.invalidate(_adminBookingsProvider),
              ),
              data: (allBookings) {
                final bookings = _query.isEmpty
                    ? allBookings
                    : allBookings.where((b) {
                        final turf = (b['turfName'] ??
                                b['turf']?['turfName'] ??
                                b['turf']?['turf_name'] ??
                                '')
                            .toString()
                            .toLowerCase();
                        final user = (b['user']?['fullName'] ??
                                b['user']?['full_name'] ??
                                '')
                            .toString()
                            .toLowerCase();
                        final id =
                            (b['bookingId'] ?? b['booking_id'] ?? '')
                                .toString()
                                .toLowerCase();
                        final st =
                            (b['bookingStatus'] ?? b['booking_status'] ?? '')
                                .toString()
                                .toLowerCase();
                        return turf.contains(_query) ||
                            user.contains(_query) ||
                            id.contains(_query) ||
                            st.contains(_query);
                      }).toList();

                return bookings.isEmpty
                    ? const EmptyStateWidget(
                        icon: Icons.receipt_long_outlined,
                        title: 'No ledger entries',
                        subtitle:
                            'No matching bookings or transactions found.',
                      )
                    : RefreshIndicator(
                        onRefresh: () async =>
                            ref.invalidate(_adminBookingsProvider),
                        color: AppColors.accent(context),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                          itemCount: bookings.length,
                          separatorBuilder: (_, __) => const Gap(12),
                          itemBuilder: (context, i) =>
                              _AdminBookingTile(j: bookings[i]),
                        ),
                      );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminBookingTile extends ConsumerWidget {
  final Map<String, dynamic> j;
  const _AdminBookingTile({required this.j});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = j['user'] as Map<String, dynamic>? ?? {};
    final turf = j['turf'] as Map<String, dynamic>? ?? {};
    final status =
        j['booking_status'] as String? ?? j['bookingStatus'] as String? ?? '';
    final payStatus =
        j['payment_status'] as String? ?? j['paymentStatus'] as String? ?? '';
    final amount = double.tryParse((j['final_amount'] ??
                j['finalAmount'] ??
                j['total_amount'] ??
                j['totalAmount'] ??
                0)
            .toString()) ??
        0;
    final date =
        j['booking_date'] as String? ?? j['bookingDate'] as String? ?? '';
    final bookingId =
        j['booking_id'] as String? ?? j['bookingId'] as String? ?? '';
    final isPaid = payStatus.toUpperCase() == 'PAID';
    final statusColor = _statusColor(context, status);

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
                    color: AppColors.raised(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: AppColors.hairline(context)),
                  ),
                  child: Icon(
                    Icons.confirmation_number_outlined,
                    size: 18,
                    color: statusColor,
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        j['turfName'] as String? ??
                            j['turf_name'] as String? ??
                            turf['turf_name'] as String? ??
                            turf['turfName'] as String? ??
                            'Turf',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                          color: AppColors.inkPrimary(context),
                        ),
                      ),
                      const Gap(2),
                      Text(
                        '#${bookingId.length > 8 ? bookingId.substring(0, 8) : bookingId}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: AppColors.inkMuted(context),
                          fontFeatures: kTabularNums,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  label: AppFormatters.toTitleCase(status),
                  color: statusColor,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.hairline(context)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Match date',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted(context),
                      ),
                    ),
                    const Gap(4),
                    Text(
                      _fmt(date),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkPrimary(context),
                        fontFeatures: kTabularNums,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Customer',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted(context),
                      ),
                    ),
                    const Gap(4),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 16,
                          color: AppColors.inkMuted(context),
                        ),
                        const Gap(4),
                        Text(
                          user['full_name'] as String? ??
                              user['fullName'] as String? ??
                              'User',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.inkPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.hairline(context)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppFormatters.formatCurrency(amount),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkPrimary(context),
                    fontFeatures: kTabularNums,
                  ),
                ),
                StatusChip(
                  label: isPaid ? 'Paid' : 'Pending',
                  color: isPaid
                      ? AppColors.positive(context)
                      : AppColors.warning,
                ),
              ],
            ),
          ),
          if (isPaid && status.toUpperCase() == 'CANCELLED')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      _showRefundDialog(context, ref, amount, bookingId),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Process refund'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.negative(context),
                    side: BorderSide(color: AppColors.negative(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showRefundDialog(
    BuildContext context,
    WidgetRef ref,
    double amount,
    String bookingId,
  ) {
    final amountController = TextEditingController(text: amount.toString());
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardSurface(dialogContext),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.panel),
        ),
        title: Text(
          'Initiate refund',
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: AppColors.inkPrimary(dialogContext),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the amount to refund back to the customer via Razorpay.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSecondary(dialogContext),
              ),
            ),
            const Gap(16),
            TextField(
              controller: amountController,
              decoration: const InputDecoration(
                labelText: 'Amount (₹)',
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final refundAmount = double.tryParse(amountController.text);
              if (refundAmount == null) return;

              final dio = ref.read(apiClientProvider);
              try {
                await dio.post('/admin/bookings/$bookingId/refund', data: {
                  'amount': refundAmount,
                  'reason': 'Admin initiated refund from Ledger',
                });
                ref.invalidate(_adminBookingsProvider);
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: const Text('Refund processed'),
                    backgroundColor: AppColors.positive(dialogContext),
                  ),
                );
              } catch (e) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text('Refund failed: $e'),
                    backgroundColor: AppColors.negative(dialogContext),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.negative(dialogContext),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Confirm refund'),
          ),
        ],
      ),
    ).whenComplete(amountController.dispose);
  }

  Color _statusColor(BuildContext context, String s) => switch (s.toUpperCase()) {
        'CONFIRMED' => AppColors.positive(context),
        'COMPLETED' => AppColors.accent(context),
        'CANCELLED' => AppColors.negative(context),
        _ => AppColors.warning,
      };

  String _fmt(String d) {
    try {
      return AppFormatters.formatDate(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }
}
