import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../booking/presentation/providers/booking_provider.dart';
import '../../data/repositories/cashfree_payment_repository.dart';
import '../providers/cashfree_payment_provider.dart';
import 'payment_failure_screen.dart';
import 'payment_processing_screen.dart';
import 'payment_success_screen.dart';

class CashfreePaymentArgs {
  final String bookingId;
  final String turfName;
  final String bookingDate;
  final String timeRange;
  final double amount;
  final String? orderId;
  final String? paymentSessionId;
  final String? environment;

  const CashfreePaymentArgs({
    required this.bookingId,
    required this.turfName,
    required this.bookingDate,
    required this.timeRange,
    required this.amount,
    this.orderId,
    this.paymentSessionId,
    this.environment,
  });
}

class PaymentScreen extends ConsumerStatefulWidget {
  final CashfreePaymentArgs args;

  const PaymentScreen({super.key, required this.args});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  bool _preferUpiIntent = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_prepareInitialOrderIfNeeded);
  }

  Future<void> _prepareInitialOrderIfNeeded() async {
    if (widget.args.orderId != null &&
        widget.args.orderId!.isNotEmpty &&
        widget.args.paymentSessionId != null &&
        widget.args.paymentSessionId!.isNotEmpty) {
      return;
    }
    await ref.read(cashfreeCheckoutProvider.notifier).prepareOrder(
          bookingId: widget.args.bookingId,
          transactionType: 'BOOKING_PAYMENT',
        );
  }

  Future<void> _startUpiCheckout() async {
    final notifier = ref.read(cashfreeCheckoutProvider.notifier);
    var order = ref.read(cashfreeCheckoutProvider).order;
    if (order == null &&
        widget.args.orderId != null &&
        widget.args.orderId!.isNotEmpty &&
        widget.args.paymentSessionId != null &&
        widget.args.paymentSessionId!.isNotEmpty) {
      order = CashfreeOrderData(
        id: widget.args.orderId!,
        bookingId: widget.args.bookingId,
        provider: 'CASHFREE',
        environment: widget.args.environment ?? 'SANDBOX',
        orderId: widget.args.orderId!,
        paymentSessionId: widget.args.paymentSessionId!,
        amount: widget.args.amount,
        currency: 'INR',
        paymentStatus: 'PENDING',
      );
    }
    order ??= await notifier.prepareOrder(
      bookingId: widget.args.bookingId,
      transactionType: 'BOOKING_PAYMENT',
    );
    if (order == null || !mounted) return;
    await notifier.launchUpiCheckout(
      order: order,
      preferUpiIntent: _preferUpiIntent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cashfreeCheckoutProvider);

    ref.listen<CashfreePaymentUiState>(cashfreeCheckoutProvider, (_, next) {
      if (!mounted) return;
      if (next.phase == CashfreeUiPhase.success && next.verification != null) {
        ref.invalidate(myBookingsProvider);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PaymentSuccessScreen(
              turfName: widget.args.turfName,
              bookingDate: widget.args.bookingDate,
              timeRange: widget.args.timeRange,
              verification: next.verification!,
            ),
          ),
        );
      } else if (next.phase == CashfreeUiPhase.failed ||
          next.phase == CashfreeUiPhase.cancelled) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PaymentFailureScreen(
              args: widget.args,
              wasCancelled: next.phase == CashfreeUiPhase.cancelled,
              errorMessage: next.errorMessage ?? 'Payment could not be completed.',
            ),
          ),
        );
      }
    });

    if (state.phase == CashfreeUiPhase.verifyingBackend) {
      return PaymentProcessingScreen(
        orderId: state.order?.orderId ?? widget.args.orderId ?? '',
        amount: widget.args.amount,
      );
    }

    final displayAmount = state.order?.amount ?? widget.args.amount;
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        backgroundColor: AppColors.canvas(context),
        foregroundColor: AppColors.inkPrimary(context),
        elevation: 0,
        title: const Text(
          'UPI Checkout',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/user/bookings');
            }
          },
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: hairline),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.args.turfName,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(8),
                  _InfoRow(
                    label: 'Date',
                    value: widget.args.bookingDate,
                  ),
                  const Gap(6),
                  _InfoRow(
                    label: 'Slot Time',
                    value: widget.args.timeRange,
                  ),
                  const Gap(12),
                  Divider(height: 1, color: hairline),
                  const Gap(12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Payable (100% Online)',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.inkSecondary(context),
                        ),
                      ),
                      Text(
                        AppFormatters.formatCurrency(displayAmount),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          fontFeatures: kTabularNums,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(20),
            Text(
              'Supported UPI Apps',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: const [
                _UpiBadge(label: 'Google Pay'),
                _UpiBadge(label: 'PhonePe'),
                _UpiBadge(label: 'Paytm'),
                _UpiBadge(label: 'BHIM UPI'),
              ],
            ),
            const Gap(16),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Launch installed UPI app directly',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              subtitle: Text(
                'Turn off to use Cashfree Web Checkout (UPI ID / QR)',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              value: _preferUpiIntent,
              activeTrackColor: accent,
              onChanged: (v) => setState(() => _preferUpiIntent = v),
            ),
            const Gap(24),
            AppButton(
              label: state.phase == CashfreeUiPhase.creatingOrder
                  ? 'Preparing Cashfree Checkout...'
                  : 'Pay ${AppFormatters.formatCurrency(displayAmount)} via UPI',
              leadingIcon: Icons.account_balance_wallet_outlined,
              isLoading: state.phase == CashfreeUiPhase.creatingOrder ||
                  state.phase == CashfreeUiPhase.verifyingBackend,
              onPressed: _startUpiCheckout,
            ),
            const Gap(12),
            Text(
              'Your booking confirms only after backend verification with Cashfree.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.inkSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.inkSecondary(context),
          ),
        ),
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

class _UpiBadge extends StatelessWidget {
  final String label;
  const _UpiBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context),
        borderRadius: BorderRadius.circular(AppRadii.tag),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.qr_code_2_rounded,
            size: 16,
            color: AppColors.accent(context),
          ),
          const Gap(6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.inkPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
