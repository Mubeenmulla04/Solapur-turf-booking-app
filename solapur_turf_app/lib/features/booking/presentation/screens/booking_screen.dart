import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../../payment/presentation/screens/payment_screen.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import '../../../turf/presentation/providers/turf_provider.dart';
import '../../domain/entities/booking.dart';
import '../providers/booking_provider.dart';

class BookingScreen extends ConsumerStatefulWidget {
  final String turfId;
  const BookingScreen({super.key, required this.turfId});

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  DateTime _selectedDate = DateTime.now();
  final List<AvailabilitySlot> _selectedSlots = [];
  final PaymentMethod _paymentMethod = PaymentMethod.fullOnline;
  late final Razorpay _razorpay;
  String? _pendingBookingId;
  String? _pendingOrderId;
  CreateBookingResult? _pendingResult;
  bool _submitting = false;
  Timer? _reservationTimer;
  Duration _remainingHold = Duration.zero;
  int _checkoutNonce = 1;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
  }

  @override
  void dispose() {
    _reservationTimer?.cancel();
    _razorpay.clear();
    super.dispose();
  }

  String get _dateString => DateFormat('yyyy-MM-dd').format(_selectedDate);

  double get _totalAmount {
    if (_selectedSlots.isEmpty) return 0;
    final turfAsync = ref.read(turfDetailProvider(widget.turfId));
    final fallbackRate = turfAsync.valueOrNull?.hourlyRate ?? 0;
    return _selectedSlots.fold<double>(
      0,
      (sum, slot) => sum + (slot.price > 0 ? slot.price : fallbackRate),
    );
  }

  void _startReservationCountdown(CreateBookingResult result) {
    _reservationTimer?.cancel();
    var target = DateTime.now().add(
      const Duration(minutes: AppConstants.reservationExpiryMinutes),
    );
    if (result.reservedUntil != null && result.reservedUntil!.isNotEmpty) {
      final parsed = DateTime.tryParse(result.reservedUntil!);
      if (parsed != null && parsed.isAfter(DateTime.now())) {
        target = parsed;
      }
    }
    setState(() {
      _pendingResult = result;
      _remainingHold = target.difference(DateTime.now());
    });
    _reservationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final diff = target.difference(DateTime.now());
      if (diff.isNegative || diff.inSeconds <= 0) {
        timer.cancel();
        setState(() => _remainingHold = Duration.zero);
      } else {
        setState(() => _remainingHold = diff);
      }
    });
  }

  void _launchPaymentCheckout(CreateBookingResult result) {
    final provider =
        (result.paymentProvider ?? AppConstants.paymentProvider).toUpperCase();
    if (provider == 'CASHFREE' &&
        result.paymentOrderId != null &&
        result.paymentOrderId!.isNotEmpty &&
        result.paymentSessionId != null &&
        result.paymentSessionId!.isNotEmpty) {
      _pendingBookingId = result.bookingId;
      _pendingOrderId = result.paymentOrderId;
      _startReservationCountdown(result);
      final turfName =
          ref.read(turfDetailProvider(widget.turfId)).valueOrNull?.turfName ??
              'Solapur Turf';
      final timeRange = _selectedSlots.isNotEmpty
          ? '${_selectedSlots.first.startTime} - ${_selectedSlots.last.endTime}'
          : 'Selected Slot';
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            args: CashfreePaymentArgs(
              bookingId: result.bookingId,
              turfName: turfName,
              bookingDate: _dateString,
              timeRange: timeRange,
              amount: result.onlineAmount,
              orderId: result.paymentOrderId,
              paymentSessionId: result.paymentSessionId,
              environment: result.cashfreeEnvironment,
            ),
          ),
        ),
      );
      return;
    }
    _openRazorpay(result);
  }

  void _openRazorpay(CreateBookingResult result) {
    _pendingBookingId = result.bookingId;
    _pendingOrderId = result.razorpayOrderId;
    _startReservationCountdown(result);
    _razorpay.open({
      'key': AppConstants.razorpayKeyId,
      'amount': (result.onlineAmount * 100).round(),
      'name': AppConstants.razorpayAppName,
      'description': '100% Online Turf Booking',
      'order_id': result.razorpayOrderId,
      'currency': result.currency,
      'prefill': {'contact': '', 'email': ''},
      'theme': {'color': '#0E7C61'},
    });
  }

  void _onPaymentSuccess(PaymentSuccessResponse response) {
    if (!mounted || _pendingBookingId == null) return;
    ref.read(bookingNotifierProvider.notifier).verifyPayment(
          bookingId: _pendingBookingId!,
          paymentId: response.paymentId ?? '',
          signature: response.signature ?? '',
          orderId: response.orderId ?? '',
        );
  }

  void _onPaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    final msg = response.message ?? 'Payment failed';
    if (_pendingOrderId != null) {
      ref.read(bookingNotifierProvider.notifier).reportPaymentFailure(
            orderId: _pendingOrderId!,
            paymentId: '',
            errorCode: response.code.toString(),
            errorMessage: msg,
          );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment failed: $msg'),
        backgroundColor: AppColors.negative(context),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _onExternalWallet(ExternalWalletResponse response) {}

  Future<void> _confirmBooking() async {
    if (_selectedSlots.isEmpty || _submitting) return;
    if (_pendingResult != null &&
        _pendingBookingId != null &&
        _remainingHold > Duration.zero) {
      _launchPaymentCheckout(_pendingResult!);
      return;
    }

    setState(() => _submitting = true);
    try {
      HapticFeedback.mediumImpact();
      _selectedSlots.sort((a, b) => a.startTime.compareTo(b.startTime));

      for (int i = 0; i < _selectedSlots.length - 1; i++) {
        final current =
            AppFormatters.parseTimeString(_selectedSlots[i].endTime);
        final next =
            AppFormatters.parseTimeString(_selectedSlots[i + 1].startTime);
        if (current != next) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Select consecutive time slots without gaps.'),
              backgroundColor: AppColors.negative(context),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }
      }

      final startTime = _selectedSlots.first.startTime;
      final endTime = _selectedSlots.last.endTime;
      final idemKey =
          'bk_${widget.turfId}_${_dateString}_${startTime}_${endTime}_$_checkoutNonce';

      await ref.read(bookingNotifierProvider.notifier).createBooking(
            turfId: widget.turfId,
            bookingDate: _dateString,
            startTime: startTime,
            endTime: endTime,
            paymentMethod: PaymentMethod.fullOnline.apiValue,
            idempotencyKey: idemKey,
          );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(bookingNotifierProvider, (_, next) {
      next.mapOrNull(
        awaitingPayment: (s) => _launchPaymentCheckout(s.result),
        success: (s) {
          ref.invalidate(myBookingsProvider);
          ref.invalidate(userProfileProvider);
          ref.invalidate(
            availableSlotsProvider(turfId: widget.turfId, date: _dateString),
          );
          _reservationTimer?.cancel();
          setState(() {
            _selectedSlots.clear();
            _pendingBookingId = null;
            _pendingOrderId = null;
            _pendingResult = null;
            _checkoutNonce++;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Booking confirmed'),
              backgroundColor: AppColors.positive(context),
              behavior: SnackBarBehavior.floating,
            ),
          );
          context.go('/user/booking-confirmation', extra: s.booking);
        },
        error: (e) {
          final msg =
              e.message.contains('Overlap') || e.message.contains('already booked')
                  ? 'That slot is already booked. Choose a different time.'
                  : e.message;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: AppColors.negative(context),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      );
    });

    final turfAsync = ref.watch(turfDetailProvider(widget.turfId));
    final slotsAsync = ref.watch(
      availableSlotsProvider(turfId: widget.turfId, date: _dateString),
    );
    final bookingState = ref.watch(bookingNotifierProvider);
    final isLoading = bookingState.maybeMap(
      creating: (_) => true,
      verifying: (_) => true,
      orElse: () => false,
    );

    final canvas = AppColors.canvas(context);
    final cardSurface = AppColors.cardSurface(context);
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: canvas,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/user/dashboard'),
          ),
          title: const Text('Book slots'),
        ),
        body: turfAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
          ),
          data: (turf) => SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Venue Context Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardSurface,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(color: hairline),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.control),
                                  image: turf.imageUrls?.isNotEmpty == true
                                      ? DecorationImage(
                                          image: CachedNetworkImageProvider(
                                              turf.imageUrls!.first),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                  color: AppColors.accentSoft(context),
                                ),
                                child: turf.imageUrls?.isEmpty ?? true
                                    ? Icon(Icons.sports_soccer_outlined,
                                        color: accent, size: 24)
                                    : null,
                              ),
                              const Gap(16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      turf.turfName,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: inkPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const Gap(4),
                                    Row(
                                      children: [
                                        Icon(Icons.location_on_outlined,
                                            size: 14, color: inkSecondary),
                                        const Gap(4),
                                        Expanded(
                                          child: Text(
                                            '${turf.city}, ${turf.state}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: inkSecondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const Gap(28),

                        // Step 1: Date
                        const _SectionHeader(number: '1', title: 'Select date'),
                        const Gap(12),
                        _DatePicker(
                          selected: _selectedDate,
                          onChanged: (d) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedDate = d;
                              _selectedSlots.clear();
                              _pendingResult = null;
                              _pendingBookingId = null;
                              _reservationTimer?.cancel();
                              _checkoutNonce++;
                            });
                          },
                        ),

                        const Gap(28),

                        // Step 2: Slots
                        const _SectionHeader(
                            number: '2', title: 'Select time slots'),
                        const Gap(12),
                        slotsAsync.when(
                          loading: () => Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: accent),
                            ),
                          ),
                          error: (e, _) => AppErrorWidget(
                            message: 'Could not load slots',
                            onRetry: () => ref.invalidate(
                              availableSlotsProvider(
                                  turfId: widget.turfId, date: _dateString),
                            ),
                          ),
                          data: (slots) => slots.isEmpty
                              ? Container(
                                  padding: const EdgeInsets.all(32),
                                  decoration: BoxDecoration(
                                    color: cardSurface,
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.card),
                                    border: Border.all(color: hairline),
                                  ),
                                  child: Center(
                                    child: Column(
                                      children: [
                                        Icon(Icons.event_busy_outlined,
                                            size: 32,
                                            color: AppColors.inkMuted(context)),
                                        const Gap(12),
                                        Text(
                                          'No slots available',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w500,
                                            color: inkPrimary,
                                          ),
                                        ),
                                        const Gap(4),
                                        Text(
                                          'Try selecting another date',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : _SlotGrid(
                                  slots: slots,
                                  selectedSlots: _selectedSlots,
                                  onToggle: (slot) {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      if (_selectedSlots.contains(slot)) {
                                        _selectedSlots.remove(slot);
                                      } else {
                                        _selectedSlots.add(slot);
                                      }
                                      _pendingResult = null;
                                      _pendingBookingId = null;
                                      _pendingOrderId = null;
                                      _reservationTimer?.cancel();
                                      _remainingHold = Duration.zero;
                                      _checkoutNonce++;
                                    });
                                  },
                                ),
                        ),

                        const Gap(28),

                        // Step 3: 100% Online Payment Info
                        const _SectionHeader(
                            number: '3', title: 'Online payment'),
                        const Gap(12),
                        _PaymentMethodSelector(
                          selected: _paymentMethod,
                          totalAmount: _totalAmount,
                        ),
                        if (_pendingBookingId != null &&
                            _remainingHold > Duration.zero) ...[
                          const Gap(16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(alpha: 0.1),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.control),
                              border: Border.all(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.timer_outlined,
                                    size: 18, color: AppColors.warning),
                                const Gap(8),
                                Expanded(
                                  child: Text(
                                    'Slot held for ${_remainingHold.inMinutes.toString().padLeft(2, '0')}:${(_remainingHold.inSeconds % 60).toString().padLeft(2, '0')}. Complete payment or verify status.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: kTabularNums,
                                      color: inkPrimary,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: isLoading
                                      ? null
                                      : () => ref
                                          .read(bookingNotifierProvider.notifier)
                                          .reconcilePayment(_pendingBookingId!),
                                  child: const Text('Verify Status'),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const Gap(28),

                        if (_selectedSlots.isNotEmpty) ...[
                          Text(
                            'Payment summary',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: inkPrimary,
                            ),
                          ),
                          const Gap(12),
                          _CheckoutReceipt(
                            turf: turf,
                            date: _selectedDate,
                            slots: _selectedSlots,
                            paymentMethod: _paymentMethod,
                            totalAmount: _totalAmount,
                          ),
                        ],
                        const Gap(96),
                      ],
                    ),
                  ),
                ),

                // Sticky Confirmation Bar
                if (_selectedSlots.isNotEmpty)
                  PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (didPop, result) async {
                      if (didPop) return;
                      final bool? exit = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Cancel Booking?'),
                          content: const Text(
                            'Exit now and release the selected slots?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Continue'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Exit'),
                            ),
                          ],
                        ),
                      );
                      if (exit == true) {
                        if (_pendingBookingId != null) {
                          await ref
                              .read(bookingNotifierProvider.notifier)
                              .cancelBooking(_pendingBookingId!);
                        }
                        if (context.mounted) Navigator.of(context).pop();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      decoration: BoxDecoration(
                        color: cardSurface,
                        border: Border(top: BorderSide(color: hairline)),
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Pay online (100%)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: inkSecondary,
                                ),
                              ),
                              Text(
                                AppFormatters.formatCurrency(_totalAmount),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: kTabularNums,
                                  color: inkPrimary,
                                ),
                              ),
                            ],
                          ),
                          const Gap(24),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: (isLoading || _submitting)
                                  ? null
                                  : _confirmBooking,
                              child: isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                          color: Colors.white, strokeWidth: 2),
                                    )
                                  : const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text('Proceed to Pay'),
                                        Gap(8),
                                        Icon(Icons.arrow_forward_rounded,
                                            size: 18),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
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

class _SectionHeader extends StatelessWidget {
  final String number;
  final String title;

  const _SectionHeader({required this.number, required this.title});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final isDark = AppColors.isDark(context);

    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: accent,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: TextStyle(
              color: isDark ? AppColors.backgroundDark : Colors.white,
              fontWeight: FontWeight.w500,
              fontFeatures: kTabularNums,
              fontSize: 13,
            ),
          ),
        ),
        const Gap(12),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}

class _DatePicker extends StatelessWidget {
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;
  const _DatePicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final days = List.generate(14, (i) => DateTime.now().add(Duration(days: i)));
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final isDark = AppColors.isDark(context);

    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const Gap(8),
        itemBuilder: (_, i) {
          final day = days[i];
          final isSelected = DateFormat('yyyy-MM-dd').format(day) ==
              DateFormat('yyyy-MM-dd').format(selected);
          final selectedFg = isDark ? AppColors.backgroundDark : Colors.white;

          return GestureDetector(
            onTap: () => onChanged(day),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              curve: AppMotion.curve,
              width: 64,
              decoration: BoxDecoration(
                color: isSelected ? accent : cardSurface,
                border: Border.all(
                  color: isSelected ? accent : hairline,
                ),
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('MMM').format(day),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? selectedFg.withValues(alpha: 0.8)
                          : inkSecondary,
                    ),
                  ),
                  const Gap(4),
                  Text(
                    DateFormat('d').format(day),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      fontFeatures: kTabularNums,
                      color: isSelected ? selectedFg : inkPrimary,
                    ),
                  ),
                  const Gap(4),
                  Text(
                    DateFormat('EEE').format(day),
                    style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? selectedFg : inkSecondary,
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
}

class _SlotGrid extends StatelessWidget {
  final List<AvailabilitySlot> slots;
  final List<AvailabilitySlot> selectedSlots;
  final ValueChanged<AvailabilitySlot> onToggle;

  const _SlotGrid({
    required this.slots,
    required this.selectedSlots,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final raised = AppColors.raised(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final isDark = AppColors.isDark(context);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 1.8,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: slots.length,
      itemBuilder: (_, i) {
        final slot = slots[i];
        final isSelected = selectedSlots.contains(slot);
        final isBooked = !slot.isAvailable;
        final selectedFg = isDark ? AppColors.backgroundDark : Colors.white;

        return GestureDetector(
          onTap: isBooked ? null : () => onToggle(slot),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.curve,
            decoration: BoxDecoration(
              color: isBooked
                  ? raised
                  : isSelected
                      ? accent
                      : cardSurface,
              border: Border.all(
                color: isBooked
                    ? hairline.withValues(alpha: 0.5)
                    : isSelected
                        ? accent
                        : hairline,
              ),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Stack(
              children: [
                if (isBooked)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(Icons.lock_outline_rounded,
                        size: 12, color: inkMuted),
                  ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        AppFormatters.formatTimeString(slot.startTime),
                        style: TextStyle(
                          fontSize: 13,
                          fontFeatures: kTabularNums,
                          color: isBooked
                              ? inkMuted
                              : isSelected
                                  ? selectedFg
                                  : inkPrimary,
                          fontWeight: FontWeight.w500,
                          decoration:
                              isBooked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const Gap(2),
                      Text(
                        '1 hr',
                        style: TextStyle(
                          fontSize: 11,
                          color: isBooked
                              ? inkMuted.withValues(alpha: 0.6)
                              : isSelected
                                  ? selectedFg.withValues(alpha: 0.8)
                                  : inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PaymentMethodSelector extends StatelessWidget {
  final PaymentMethod selected;
  final double totalAmount;

  const _PaymentMethodSelector({
    required this.selected,
    required this.totalAmount,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: accent, size: 22),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selected.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                const Gap(4),
                Text(
                  totalAmount > 0
                      ? 'Pay ${AppFormatters.formatCurrency(totalAmount)} via UPI / Cashfree Online Checkout. Unpaid holds expire after 10 minutes.'
                      : 'Select slots above to calculate exact pricing.',
                  style: TextStyle(
                    fontSize: 13,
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

class _CheckoutReceipt extends StatelessWidget {
  final TurfListing turf;
  final DateTime date;
  final List<AvailabilitySlot> slots;
  final PaymentMethod paymentMethod;
  final double totalAmount;

  const _CheckoutReceipt({
    required this.turf,
    required this.date,
    required this.slots,
    required this.paymentMethod,
    required this.totalAmount,
  });

  @override
  Widget build(BuildContext context) {
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);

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
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _ReceiptRow(
                    label: 'Date', value: AppFormatters.formatDate(date)),
                const Gap(12),
                _ReceiptRow(
                    label: 'Duration', value: '${slots.length} Hours'),
                const Gap(12),
                _ReceiptRow(
                    label: 'Base rate',
                    value: '${AppFormatters.formatCurrency(turf.hourlyRate)} / hr'),
                const Gap(16),
                Divider(color: hairline),
                const Gap(16),
                _ReceiptRow(
                  label: 'Booking total',
                  value: AppFormatters.formatCurrency(totalAmount),
                  emphasize: true,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(AppRadii.card),
              ),
            ),
            child: _ReceiptRow(
              label: '100% online checkout',
              value: AppFormatters.formatCurrency(totalAmount),
              color: accent,
              emphasize: true,
              valueSize: 17,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final Color? color;
  final double valueSize;

  const _ReceiptRow({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.color,
    this.valueSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: AppColors.inkSecondary(context),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: valueSize,
            fontWeight: emphasize ? FontWeight.w600 : FontWeight.w500,
            fontFeatures: kTabularNums,
            color: color ?? AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}
