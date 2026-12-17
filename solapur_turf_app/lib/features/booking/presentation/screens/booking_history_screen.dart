import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import 'package:go_router/go_router.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import '../../../turf/presentation/providers/turf_provider.dart';
import '../../domain/entities/booking.dart';
import '../providers/booking_provider.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import 'user_refunds_screen.dart';

class BookingHistoryScreen extends ConsumerWidget {
  const BookingHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.backgroundLight,
        iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
        centerTitle: false,
        title: const Text(
          'My Bookings',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
            color: AppColors.textPrimaryLight,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/user/refunds'),
            icon: const Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
            label: const Text('Refunds', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: bookingsAsync.when(
        loading: () => const AppLoadingIndicator(message: 'Fetching your bookings...'),
        error: (e, _) => AppErrorWidget(
          message: e is Failure ? e.userMessage : e.toString(),
          onRetry: () => ref.invalidate(myBookingsProvider),
        ),
        data: (bookings) => bookings.isEmpty
            ? EmptyStateWidget(
                icon: Icons.receipt_long_outlined,
                title: 'No Bookings Found',
                subtitle: 'Your turf bookings will appear here.',
                actionLabel: 'Book Now',
                onAction: () => context.push('/user/browse'),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(myBookingsProvider),
                color: AppColors.primary,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                  itemCount: bookings.length,
                  separatorBuilder: (_, __) => const Gap(20),
                  itemBuilder: (_, i) =>
                      _BookingTicketCard(booking: bookings[i]),
                ),
              ),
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
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Color get _statusColor => switch (booking.bookingStatus) {
        BookingStatus.confirmed => AppColors.success,
        BookingStatus.completed => AppColors.textSecondaryLight,
        BookingStatus.cancelled => AppColors.error,
        BookingStatus.expired => AppColors.textHint,
        BookingStatus.inProgress => AppColors.warning,
        _ => AppColors.primary,
      };

  IconData get _statusIcon => switch (booking.bookingStatus) {
        BookingStatus.confirmed => Icons.check_circle_rounded,
        BookingStatus.completed => Icons.history_rounded,
        BookingStatus.cancelled => Icons.cancel_rounded,
        BookingStatus.expired => Icons.timer_off_rounded,
        BookingStatus.inProgress => Icons.directions_run_rounded,
        _ => Icons.pending_actions_rounded,
      };

  Future<void> _cancelBooking() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cancel Booking',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
            'Are you sure you want to cancel this booking? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Keep It'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: const Text('Cancel Booking',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(bookingNotifierProvider.notifier).cancelBooking(booking.bookingId);
      ref.invalidate(myBookingsProvider);
      ref.invalidate(userProfileProvider);
      ref.invalidate(myRefundsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Booking cancelled successfully'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        final msg = e is Failure ? e.userMessage : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to cancel: $msg'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _showQrPass() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Booking Pass',
            style:
                TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.qr_code_2_rounded,
                      size: 80, color: AppColors.primaryDark),
                    const Gap(4),
                    Text(
                      '#${_shortId(booking.bookingId)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: 1.5,
                        color: AppColors.primaryDark),
                    ),
                  ],
                ),
              ),
            ),
            const Gap(16),
            Text(
              booking.turfName,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const Gap(6),
            Text(
              '${_formatDate(booking.bookingDate)}\n${AppFormatters.formatTimeString(booking.startTime)} – ${AppFormatters.formatTimeString(booking.endTime)}',
              style: const TextStyle(
                  color: AppColors.textSecondaryLight, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close',
                style: TextStyle(color: AppColors.primary)),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCancelled = booking.bookingStatus == BookingStatus.cancelled;
    final isCompleted = booking.bookingStatus == BookingStatus.completed;
    final isFaded = isCancelled || isCompleted;

    return Opacity(
      opacity: isFaded ? 0.7 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isCancelled ? AppColors.error.withValues(alpha: 0.3) : AppColors.dividerLight,
            width: isCancelled ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadowLight.withValues(alpha: isFaded ? 0.02 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            // ── Upper Ticket Section ──
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _statusColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(_statusIcon, color: _statusColor, size: 24),
                      ),
                      const Gap(16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.turfName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimaryLight,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Gap(4),
                            Text(
                              'Booking ID: #${_shortId(booking.bookingId)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textHint,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Gap(24),
                  
                  // Date & Time Block
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Date', style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                            const Gap(4),
                            Text(
                              _formatDate(booking.bookingDate),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 40, color: AppColors.dividerLight),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Time Slots', style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                              const Gap(4),
                              Text(
                                '${AppFormatters.formatTimeString(booking.startTime)}\n${AppFormatters.formatTimeString(booking.endTime)}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimaryLight,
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
            
            // ── Dashed Divider Ticket Cutout ──
            Row(
              children: [
                _buildCutout(isLeft: true),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Flex(
                          direction: Axis.horizontal,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(
                            (constraints.hasBoundedWidth ? constraints.maxWidth : 300.0) ~/ 10,
                            (index) => const SizedBox(
                              width: 4,
                              height: 1.5,
                              child: DecoratedBox(
                                decoration: BoxDecoration(color: AppColors.dividerLight),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                _buildCutout(isLeft: false),
              ],
            ),

            // ── Bottom Section (Financials) ──
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              decoration: BoxDecoration(
                color: isCancelled ? AppColors.errorContainer.withValues(alpha: 0.3) : AppColors.surfaceVariantLight.withValues(alpha: 0.4),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Amount',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textSecondaryLight, fontWeight: FontWeight.w500),
                        ),
                        const Gap(4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              AppFormatters.formatCurrency(booking.totalAmount),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: isCancelled ? AppColors.error : AppColors.textPrimaryLight,
                                decoration: isCancelled ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            const Gap(8),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: booking.paymentStatus == PaymentStatus.paid
                                      ? AppColors.primaryContainer
                                      : AppColors.surfaceLight,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.dividerLight),
                                ),
                                child: Text(
                                  booking.paymentMethod.label,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: booking.paymentStatus == PaymentStatus.paid
                                        ? AppColors.primary
                                        : AppColors.textSecondaryLight,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Gap(16),
                  
                   // Action Button or Status Chip
                  booking.bookingStatus == BookingStatus.confirmed
                    ? Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _showQrPass,
                            icon: const Icon(Icons.qr_code, size: 16, color: AppColors.primary),
                            label: const Text('Pass', style: TextStyle(color: AppColors.primary)),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.zero,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _rescheduleBooking,
                            icon: const Icon(Icons.event_repeat_rounded, size: 16, color: AppColors.secondary),
                            label: const Text('Reschedule', style: TextStyle(color: AppColors.secondary, fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.zero,
                              side: const BorderSide(color: AppColors.secondary),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                          ),
                          _cancelling
                            ? const SizedBox(
                                width: 22, height: 22,
                                child: CircularProgressIndicator(
                                    color: AppColors.error, strokeWidth: 2))
                            : OutlinedButton(
                                onPressed: _cancelBooking,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size.zero,
                                  side: const BorderSide(color: AppColors.error),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                child: const Text('Cancel',
                                    style: TextStyle(color: AppColors.error, fontSize: 12)),
                              ),
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusChip(
                            label: booking.bookingStatus.label,
                            color: _statusColor,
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
                              icon: const Icon(Icons.star_rounded, size: 14, color: Colors.white),
                              label: const Text('Rate', style: TextStyle(fontSize: 12, color: Colors.white)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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

  Widget _buildCutout({required bool isLeft}) {
    return SizedBox(
      height: 24,
      width: 12,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.backgroundLight,
          border: Border(
            top: const BorderSide(color: AppColors.dividerLight),
            bottom: const BorderSide(color: AppColors.dividerLight),
            right: isLeft ? const BorderSide(color: AppColors.dividerLight) : BorderSide.none,
            left: !isLeft ? const BorderSide(color: AppColors.dividerLight) : BorderSide.none,
          ),
          borderRadius: BorderRadius.horizontal(
            right: Radius.circular(isLeft ? 12 : 0),
            left: Radius.circular(!isLeft ? 12 : 0),
          ),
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
      setState(() => _error = 'Please pick contiguous consecutive time slots.');
      return;
    }
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Please enter a short reschedule reason.');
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

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.backgroundLight,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Reschedule Booking',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const Gap(4),
            Text(
              widget.booking.turfName,
              style: const TextStyle(
                color: AppColors.textSecondaryLight,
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
              icon: const Icon(Icons.calendar_today_rounded, size: 18),
              label: Text(DateFormat('EEE, d MMM yyyy').format(_selectedDate)),
            ),
            const Gap(14),
            slotsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (e, _) => Text(
                'Could not load slots: ${e is Failure ? e.userMessage : e}',
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
              data: (slots) {
                final available = slots.where((s) => s.isAvailable).toList();
                if (available.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No open slots on this date. Pick another date.',
                      style: TextStyle(color: AppColors.textSecondaryLight),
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
                      ),
                      selected: selected,
                      selectedColor: AppColors.primaryContainer,
                      onSelected: _submitting ? null : (_) => _toggleSlot(slot),
                    );
                  }).toList(),
                );
              },
            ),
            const Gap(14),
            TextField(
              controller: _reasonCtrl,
              enabled: !_submitting,
              decoration: InputDecoration(
                labelText: 'Reason for Reschedule',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            if (_error != null) ...[
              const Gap(10),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ],
            const Gap(18),
            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Confirm New Slot',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
