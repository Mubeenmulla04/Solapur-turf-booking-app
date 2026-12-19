import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import '../../../turf/presentation/providers/turf_provider.dart';
import '../../domain/entities/booking.dart';
import '../providers/booking_provider.dart';
import 'user_refunds_screen.dart';

enum _BookingFilter {
  all('All'),
  upcoming('Upcoming'),
  pending('Pending'),
  completed('Completed'),
  cancelled('Cancelled');

  final String label;
  const _BookingFilter(this.label);
}

enum _BookingSort {
  activeFirst('Active first'),
  newestDate('Newest slot'),
  oldestDate('Oldest slot');

  final String label;
  const _BookingSort(this.label);
}

class BookingHistoryScreen extends ConsumerStatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  ConsumerState<BookingHistoryScreen> createState() =>
      _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends ConsumerState<BookingHistoryScreen> {
  _BookingFilter _selectedFilter = _BookingFilter.all;
  _BookingSort _selectedSort = _BookingSort.activeFirst;

  bool _matchesFilter(Booking b, _BookingFilter filter) => switch (filter) {
        _BookingFilter.all => true,
        _BookingFilter.upcoming => b.bookingStatus == BookingStatus.confirmed ||
            b.bookingStatus == BookingStatus.inProgress,
        _BookingFilter.pending => b.bookingStatus == BookingStatus.pending,
        _BookingFilter.completed => b.bookingStatus == BookingStatus.completed,
        _BookingFilter.cancelled =>
          b.bookingStatus == BookingStatus.cancelled ||
              b.bookingStatus == BookingStatus.expired ||
              b.bookingStatus == BookingStatus.noShow,
      };

  int _statusRank(BookingStatus s) => switch (s) {
        BookingStatus.inProgress => 0,
        BookingStatus.confirmed => 1,
        BookingStatus.pending => 2,
        BookingStatus.completed => 3,
        BookingStatus.cancelled ||
        BookingStatus.expired ||
        BookingStatus.noShow =>
          4,
      };

  DateTime _slotDateTime(Booking b) {
    try {
      final t = b.startTime.split(':').length == 2
          ? '${b.startTime}:00'
          : b.startTime;
      return DateTime.parse('${b.bookingDate} $t');
    } catch (_) {
      return DateTime(2000);
    }
  }

  List<Booking> _arrangeBookings(List<Booking> raw) {
    final filtered =
        raw.where((b) => _matchesFilter(b, _selectedFilter)).toList();

    filtered.sort((a, b) {
      if (_selectedSort == _BookingSort.newestDate) {
        return _slotDateTime(b).compareTo(_slotDateTime(a));
      }
      if (_selectedSort == _BookingSort.oldestDate) {
        return _slotDateTime(a).compareTo(_slotDateTime(b));
      }

      // Default: Active/Upcoming & Pending at top; Completed next; Cancelled at bottom.
      final rankCmp =
          _statusRank(a.bookingStatus).compareTo(_statusRank(b.bookingStatus));
      if (rankCmp != 0) return rankCmp;

      final aIsActive = _statusRank(a.bookingStatus) <= 2;
      if (aIsActive) {
        // Nearest upcoming/active slot first
        return _slotDateTime(a).compareTo(_slotDateTime(b));
      }
      // Completed / Cancelled: most recent date first
      return _slotDateTime(b).compareTo(_slotDateTime(a));
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(myBookingsProvider);
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: const Text('My bookings'),
          actions: [
            TextButton.icon(
              onPressed: () => context.push('/user/refunds'),
              icon: Icon(Icons.receipt_long_outlined, size: 18, color: accent),
              label: const Text('Refunds'),
            ),
          ],
        ),
        body: bookingsAsync.when(
          loading: () => const AppLoadingIndicator(message: 'Loading bookings'),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(myBookingsProvider),
          ),
          data: (bookings) {
            if (bookings.isEmpty) {
              return EmptyStateWidget(
                icon: Icons.receipt_long_outlined,
                title: 'No bookings found',
                subtitle: 'Your turf bookings will appear here.',
                actionLabel: 'Book Now',
                onAction: () => context.push('/user/browse'),
              );
            }

            final arranged = _arrangeBookings(bookings);
            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(myBookingsProvider),
              color: accent,
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.canvas(context),
                      border: Border(
                        bottom: BorderSide(color: hairline),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _BookingFilter.values.map((filter) {
                              final count = bookings
                                  .where((b) => _matchesFilter(b, filter))
                                  .length;
                              final selected = _selectedFilter == filter;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text('${filter.label} ($count)'),
                                  selected: selected,
                                  selectedColor: AppColors.accentSoft(context),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: selected
                                        ? accent
                                        : AppColors.inkSecondary(context),
                                  ),
                                  side: BorderSide(
                                    color: selected ? accent : hairline,
                                  ),
                                  onSelected: (_) {
                                    HapticFeedback.selectionClick();
                                    setState(() => _selectedFilter = filter);
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const Gap(8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Showing ${arranged.length} of ${bookings.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontFeatures: kTabularNums,
                                  color: AppColors.inkSecondary(context),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Gap(8),
                            PopupMenuButton<_BookingSort>(
                              initialValue: _selectedSort,
                              onSelected: (sort) =>
                                  setState(() => _selectedSort = sort),
                              itemBuilder: (_) => _BookingSort.values
                                  .map((s) => PopupMenuItem(
                                        value: s,
                                        child: Text(s.label),
                                      ))
                                  .toList(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface(context),
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.control),
                                  border: Border.all(color: hairline),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.sort_rounded,
                                      size: 15,
                                      color: accent,
                                    ),
                                    const Gap(5),
                                    Text(
                                      _selectedSort.label,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.inkPrimary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: arranged.isEmpty
                        ? EmptyStateWidget(
                            icon: Icons.filter_list_off_rounded,
                            title:
                                'No ${_selectedFilter.label.toLowerCase()} bookings',
                            subtitle:
                                'Try switching filters to view other bookings.',
                            actionLabel: 'Show All',
                            onAction: () => setState(
                              () => _selectedFilter = _BookingFilter.all,
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                            itemCount: arranged.length,
                            separatorBuilder: (_, __) => const Gap(16),
                            itemBuilder: (_, i) =>
                                _BookingTicketCard(booking: arranged[i]),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BookingTicketCard extends ConsumerStatefulWidget {
  final Booking booking;
  const _BookingTicketCard({required this.booking});

  @override
  ConsumerState<_BookingTicketCard> createState() => _BookingTicketCardState();
}

class _BookingTicketCardState extends ConsumerState<_BookingTicketCard> {
  bool _cancelling = false;

  Booking get booking => widget.booking;

  String _shortId(String id) =>
      (id.length >= 8 ? id.substring(0, 8) : id).toUpperCase();

  Future<void> _rescheduleBooking() async {
    HapticFeedback.lightImpact();
    final updated = await showModalBottomSheet<Booking>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RescheduleSheet(booking: booking),
    );
    if (updated != null && mounted) {
      ref.invalidate(myBookingsProvider);
      ref.invalidate(myRefundsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Rescheduled to ${_formatDate(updated.bookingDate)} '
            '(${AppFormatters.formatTimeString(updated.startTime)} – '
            '${AppFormatters.formatTimeString(updated.endTime)})',
          ),
          backgroundColor: AppColors.positive(context),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Color _statusColor(BuildContext context) => switch (booking.bookingStatus) {
        BookingStatus.confirmed => AppColors.positive(context),
        BookingStatus.completed => AppColors.inkSecondary(context),
        BookingStatus.cancelled => AppColors.negative(context),
        BookingStatus.expired => AppColors.inkMuted(context),
        BookingStatus.inProgress => AppColors.warning,
        _ => AppColors.accent(context),
      };

  IconData get _statusIcon => switch (booking.bookingStatus) {
        BookingStatus.confirmed => Icons.check_circle_outline_rounded,
        BookingStatus.completed => Icons.history_rounded,
        BookingStatus.cancelled => Icons.cancel_outlined,
        BookingStatus.expired => Icons.timer_off_outlined,
        BookingStatus.inProgress => Icons.directions_run_rounded,
        _ => Icons.pending_actions_outlined,
      };

  Future<void> _cancelBooking() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: const Text(
          'Cancel this booking? Refund eligibility depends on venue timing rules.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.negative(dialogCtx),
              foregroundColor: Colors.white,
            ),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref
          .read(bookingNotifierProvider.notifier)
          .cancelBooking(booking.bookingId);
      ref.invalidate(myBookingsProvider);
      ref.invalidate(userProfileProvider);
      ref.invalidate(myRefundsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Booking cancelled'),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e is Failure ? e.userMessage : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to cancel: $msg'),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _showQrPass() {
    final accent = AppColors.accent(context);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Booking pass'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_2_rounded, size: 76, color: accent),
                    const Gap(4),
                    Text(
                      '#${_shortId(booking.bookingId)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                        fontFeatures: kTabularNums,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Gap(16),
            Text(
              booking.turfName,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: AppColors.inkPrimary(context),
              ),
              textAlign: TextAlign.center,
            ),
            const Gap(4),
            Text(
              '${_formatDate(booking.bookingDate)}\n${AppFormatters.formatTimeString(booking.startTime)} – ${AppFormatters.formatTimeString(booking.endTime)}',
              style: TextStyle(
                color: AppColors.inkSecondary(context),
                fontSize: 13,
                fontFeatures: kTabularNums,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCancelled = booking.bookingStatus == BookingStatus.cancelled;
    final isCompleted = booking.bookingStatus == BookingStatus.completed;
    final isFaded = isCancelled || isCompleted;
    final statusCol = _statusColor(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final accent = AppColors.accent(context);
    final neg = AppColors.negative(context);

    return Opacity(
      opacity: isFaded ? 0.78 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: cardSurface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: isCancelled ? neg.withValues(alpha: 0.35) : hairline,
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: statusCol.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                        ),
                        child: Icon(_statusIcon, color: statusCol, size: 20),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.turfName,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: inkPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Gap(4),
                            Text(
                              'Booking #${_shortId(booking.bookingId)}',
                              style: TextStyle(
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
                  const Gap(20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Date',
                                style:
                                    TextStyle(fontSize: 12, color: inkSecondary)),
                            const Gap(4),
                            Text(
                              _formatDate(booking.bookingDate),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                fontFeatures: kTabularNums,
                                color: inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 36, color: hairline),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Time slots',
                                  style: TextStyle(
                                      fontSize: 12, color: inkSecondary)),
                              const Gap(4),
                              Text(
                                '${AppFormatters.formatTimeString(booking.startTime)}\n${AppFormatters.formatTimeString(booking.endTime)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: kTabularNums,
                                  color: inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: hairline),

            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: isCancelled
                    ? neg.withValues(alpha: 0.05)
                    : AppColors.raised(context),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadii.card),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total amount',
                            style: TextStyle(fontSize: 12, color: inkSecondary),
                          ),
                          const Gap(4),
                          Text(
                            AppFormatters.formatCurrency(booking.totalAmount),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularNums,
                              color: isCancelled ? neg : inkPrimary,
                              decoration: isCancelled
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const Gap(12),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: booking.paymentStatus == PaymentStatus.paid
                                ? AppColors.accentSoft(context)
                                : cardSurface,
                            borderRadius: BorderRadius.circular(AppRadii.tag),
                            border: Border.all(color: hairline),
                          ),
                          child: Text(
                            booking.paymentMethod.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: booking.paymentStatus == PaymentStatus.paid
                                  ? accent
                                  : inkSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(12),
                  booking.bookingStatus == BookingStatus.confirmed
                      ? Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _showQrPass,
                              icon: Icon(Icons.qr_code_rounded,
                                  size: 16, color: accent),
                              label: Text('Pass',
                                  style:
                                      TextStyle(color: accent, fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size.zero,
                                side: BorderSide(color: accent),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _rescheduleBooking,
                              icon: const Icon(Icons.event_repeat_rounded,
                                  size: 16, color: AppColors.secondary),
                              label: const Text('Reschedule',
                                  style: TextStyle(
                                      color: AppColors.secondary,
                                      fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size.zero,
                                side: const BorderSide(
                                    color: AppColors.secondary),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                              ),
                            ),
                            _cancelling
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        color: neg, strokeWidth: 2),
                                  )
                                : OutlinedButton(
                                    onPressed: _cancelBooking,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: Size.zero,
                                      side: BorderSide(color: neg),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                    ),
                                    child: Text('Cancel',
                                        style: TextStyle(
                                            color: neg, fontSize: 12)),
                                  ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            StatusChip(
                              label: booking.bookingStatus.label,
                              color: statusCol,
                            ),
                            if (isCompleted) ...[
                              const Gap(8),
                              ElevatedButton.icon(
                                onPressed: () {
                                  context.pushNamed(
                                    'submitReview',
                                    pathParameters: {'turfId': booking.turfId},
                                    extra: {'turfName': booking.turfName},
                                  );
                                },
                                icon: const Icon(Icons.star_rounded, size: 14),
                                label: const Text('Rate',
                                    style: TextStyle(fontSize: 12)),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ],
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String date) {
    try {
      final parsed = DateTime.parse(date);
      return DateFormat('EEE, d MMM yyyy').format(parsed);
    } catch (_) {
      return date;
    }
  }
}

class _RescheduleSheet extends ConsumerStatefulWidget {
  final Booking booking;
  const _RescheduleSheet({required this.booking});

  @override
  ConsumerState<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends ConsumerState<_RescheduleSheet> {
  late DateTime _selectedDate;
  final List<AvailabilitySlot> _selectedSlots = [];
  final _reasonCtrl = TextEditingController(text: 'Schedule conflict');
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.tryParse(widget.booking.bookingDate) ??
        DateTime.now().add(const Duration(days: 1));
    final today = DateTime.now();
    final minDate = DateTime(today.year, today.month, today.day);
    if (_selectedDate.isBefore(minDate)) {
      _selectedDate = minDate;
    }
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  String get _dateString => DateFormat('yyyy-MM-dd').format(_selectedDate);

  void _toggleSlot(AvailabilitySlot slot) {
    setState(() {
      _error = null;
      if (_selectedSlots.any((s) => s.startTime == slot.startTime)) {
        _selectedSlots.removeWhere((s) => s.startTime == slot.startTime);
      } else {
        _selectedSlots.add(slot);
        _selectedSlots.sort((a, b) => a.startTime.compareTo(b.startTime));
      }
    });
  }

  bool get _isContiguous {
    if (_selectedSlots.length <= 1) return _selectedSlots.isNotEmpty;
    for (var i = 0; i < _selectedSlots.length - 1; i++) {
      if (_selectedSlots[i].endTime != _selectedSlots[i + 1].startTime) {
        return false;
      }
    }
    return true;
  }

  Future<void> _submit() async {
    if (_selectedSlots.isEmpty) {
      setState(() => _error = 'Select at least one available time slot.');
      return;
    }
    if (!_isContiguous) {
      setState(() => _error = 'Pick consecutive time slots.');
      return;
    }
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Enter a short reschedule reason.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final updated =
          await ref.read(bookingNotifierProvider.notifier).rescheduleBooking(
                bookingId: widget.booking.bookingId,
                newDate: _dateString,
                newStartTime: _selectedSlots.first.startTime,
                newEndTime: _selectedSlots.last.endTime,
                reason: reason,
              );
      if (mounted) Navigator.pop(context, updated);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is Failure ? e.userMessage : e.toString();
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final slotsAsync = ref.watch(
      availableSlotsProvider(
        turfId: widget.booking.turfId,
        date: _dateString,
      ),
    );
    final accent = AppColors.accent(context);
    final neg = AppColors.negative(context);

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: AppColors.canvas(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.panel),
        ),
        border: Border(top: BorderSide(color: AppColors.hairline(context))),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Reschedule Booking',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(4),
            Text(
              widget.booking.turfName,
              style: TextStyle(
                color: AppColors.inkSecondary(context),
                fontSize: 13,
              ),
            ),
            const Gap(16),
            OutlinedButton.icon(
              onPressed: _submitting
                  ? null
                  : () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(now.year, now.month, now.day),
                        lastDate: now.add(const Duration(days: 30)),
                      );
                      if (picked != null && mounted) {
                        setState(() {
                          _selectedDate = picked;
                          _selectedSlots.clear();
                          _error = null;
                        });
                      }
                    },
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(DateFormat('EEE, d MMM yyyy').format(_selectedDate)),
            ),
            const Gap(16),
            slotsAsync.when(
              loading: () => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
                ),
              ),
              error: (e, _) => Text(
                'Could not load slots: ${e is Failure ? e.userMessage : e}',
                style: TextStyle(color: neg, fontSize: 13),
              ),
              data: (slots) {
                final available = slots.where((s) => s.isAvailable).toList();
                if (available.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No open slots on this date. Pick another date.',
                      style: TextStyle(color: AppColors.inkSecondary(context)),
                    ),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: available.map((slot) {
                    final selected = _selectedSlots
                        .any((s) => s.startTime == slot.startTime);
                    return ChoiceChip(
                      label: Text(
                        '${AppFormatters.formatTimeString(slot.startTime)} '
                        '- ${AppFormatters.formatTimeString(slot.endTime)}',
                        style: const TextStyle(fontFeatures: kTabularNums),
                      ),
                      selected: selected,
                      selectedColor: AppColors.accentSoft(context),
                      onSelected: _submitting ? null : (_) => _toggleSlot(slot),
                    );
                  }).toList(),
                );
              },
            ),
            const Gap(16),
            TextField(
              controller: _reasonCtrl,
              enabled: !_submitting,
              decoration: const InputDecoration(
                labelText: 'Reason for reschedule',
              ),
            ),
            if (_error != null) ...[
              const Gap(12),
              Text(_error!, style: TextStyle(color: neg, fontSize: 12)),
            ],
            const Gap(20),
            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Confirm New Slot'),
            ),
          ],
        ),
      ),
    );
  }
}
