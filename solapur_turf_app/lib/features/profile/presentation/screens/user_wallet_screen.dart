import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/profile_provider.dart';
import '../providers/wallet_provider.dart';
import '../../../payment/presentation/providers/cashfree_payment_provider.dart';

class UserWalletScreen extends ConsumerStatefulWidget {
  const UserWalletScreen({super.key});

  @override
  ConsumerState<UserWalletScreen> createState() => _UserWalletScreenState();
}

class _UserWalletScreenState extends ConsumerState<UserWalletScreen> {
  late final Razorpay _razorpay;
  String? _pendingOrderId;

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
    _razorpay.clear();
    super.dispose();
  }

  void _onPaymentSuccess(PaymentSuccessResponse response) {
    if (_pendingOrderId == null) return;
    ref.read(walletTopUpProvider.notifier).verifyPayment(
          orderId: _pendingOrderId!,
          paymentId: response.paymentId ?? '',
          signature: response.signature ?? '',
        );
  }

  void _onPaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    if (_pendingOrderId != null) {
      ref.read(walletTopUpProvider.notifier).reportPaymentFailure(
            orderId: _pendingOrderId!,
            paymentId: '',
            errorCode: response.code.toString(),
            errorMessage: response.message ?? 'Payment failed',
          );
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Payment failed: ${response.message}')),
    );
  }

  void _onExternalWallet(ExternalWalletResponse response) {}

  Future<double?> _promptAmountDialog({
    required String title,
    required String confirmLabel,
    required double minAmount,
    required double maxAmount,
    List<int> presets = const [200, 500, 1000],
  }) async {
    final ctrl = TextEditingController(
        text: presets.isNotEmpty ? presets[1].toString() : '500');
    String? errText;
    final selected = await showDialog<double>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (presets.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  children: presets
                      .map((p) => ActionChip(
                            label: Text('₹$p',
                                style:
                                    const TextStyle(fontFeatures: kTabularNums)),
                            onPressed: () {
                              ctrl.text = p.toString();
                              setModalState(() => errText = null);
                            },
                          ))
                      .toList(),
                ),
                const Gap(12),
              ],
              TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixText: '₹ ',
                  errorText: errText,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final val = double.tryParse(ctrl.text.trim());
                if (val == null || val < minAmount || val > maxAmount) {
                  setModalState(() => errText =
                      'Enter between ₹${minAmount.toInt()} and ₹${maxAmount.toInt()}');
                  return;
                }
                Navigator.pop(ctx, val);
              },
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    return selected;
  }

  Future<void> _startTopUp() async {
    final amount = await _promptAmountDialog(
      title: 'Add funds to wallet',
      confirmLabel: 'Proceed to Pay',
      minAmount: 10,
      maxAmount: 50000,
    );
    if (amount == null || !mounted) return;

    final result =
        await ref.read(walletTopUpProvider.notifier).createOrder(amount: amount);
    if (result == null || !mounted) return;

    final provider =
        (result['provider'] ?? AppConstants.paymentProvider).toString().toUpperCase();
    final sessionId = (result['paymentSessionId'] ?? '').toString();
    final orderId = (result['orderId'] ?? result['id'] ?? '').toString();

    if (provider == 'CASHFREE' && orderId.isNotEmpty && sessionId.isNotEmpty) {
      await ref.read(cashfreePaymentServiceProvider).startCheckout(
            orderId: orderId,
            paymentSessionId: sessionId,
            environment: result['environment']?.toString(),
            onGatewayReturned: (returnedOrderId) {
              if (!mounted) return;
              ref.read(walletTopUpProvider.notifier).verifyCashfreePayment(
                    orderId: returnedOrderId,
                  );
            },
            onGatewayError: (msg, _) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('UPI top-up failed: $msg'),
                  backgroundColor: AppColors.negative(context),
                ),
              );
            },
          );
      return;
    }

    final rawAmount = result['amount'];
    final paise = rawAmount is num
        ? rawAmount.toInt()
        : (double.tryParse(rawAmount?.toString() ?? '')?.toInt() ??
            (amount * 100).round());
    if (orderId.isEmpty || paise <= 0) return;

    _pendingOrderId = orderId;
    _razorpay.open({
      'key': AppConstants.razorpayKeyId,
      'amount': paise,
      'name': AppConstants.razorpayAppName,
      'description': 'Add funds to wallet',
      'order_id': orderId,
      'prefill': {'contact': '', 'email': ''},
      'theme': {'color': '#0E7C61'},
    });
  }

  Future<void> _startWithdraw(double currentBalance) async {
    if (currentBalance < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Minimum ₹10 required to withdraw'),
          backgroundColor: AppColors.negative(context),
        ),
      );
      return;
    }
    final maxWithdraw = currentBalance < 50000 ? currentBalance : 50000.0;
    final amount = await _promptAmountDialog(
      title: 'Withdraw wallet balance',
      confirmLabel: 'Withdraw',
      minAmount: 10,
      maxAmount: maxWithdraw,
      presets: [100, 200, 500].where((p) => p <= maxWithdraw).toList(),
    );
    if (amount == null || !mounted) return;

    await ref.read(walletTopUpProvider.notifier).withdrawFunds(
          amount: amount,
          reason: 'Customer wallet withdrawal',
        );
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);
    final transactionsAsync = ref.watch(walletTransactionsProvider);

    ref.listen(walletTopUpProvider, (prev, next) {
      if (!mounted) return;
      next.whenOrNull(
        data: (_) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Wallet updated'),
              backgroundColor: AppColors.positive(context),
            ),
          );
        },
        error: (e, __) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update wallet: $e'),
              backgroundColor: AppColors.negative(context),
            ),
          );
        },
      );
    });

    final accent = AppColors.accent(context);
    final isDark = AppColors.isDark(context);
    final cardSurface = AppColors.cardSurface(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('My wallet')),
        body: profileAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, trace) =>
              Center(child: Text('Failed to load wallet data: $e')),
          data: (user) {
            final balance = user.walletBalance.toStringAsFixed(2);
            final points = user.loyaltyPoints;
            final walletBg =
                isDark ? AppColors.surfaceDark : AppColors.textPrimaryLight;
            final walletBorder =
                isDark ? AppColors.dividerDark : const Color(0xFF2B2E29);

            return RefreshIndicator(
              color: accent,
              onRefresh: () async {
                ref.invalidate(userProfileProvider);
                ref.invalidate(walletTransactionsProvider);
              },
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                children: [
                  // Wallet Balance Ledger Pass
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: walletBg,
                      borderRadius: BorderRadius.circular(AppRadii.panel),
                      border: Border.all(color: walletBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Available balance',
                              style: TextStyle(
                                color: AppColors.textSecondaryDark,
                                fontSize: 13,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.tag),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.stars_rounded,
                                      color: AppColors.warning, size: 16),
                                  const Gap(4),
                                  Text(
                                    '$points pts',
                                    style: const TextStyle(
                                      color: AppColors.textPrimaryDark,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: kTabularNums,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Gap(12),
                        Text(
                          '₹$balance',
                          style: const TextStyle(
                            color: AppColors.textPrimaryDark,
                            fontSize: 32,
                            fontWeight: FontWeight.w500,
                            fontFeatures: kTabularNums,
                          ),
                        ),
                        const Gap(20),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _startTopUp,
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Add Funds'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryLight,
                                  foregroundColor: AppColors.backgroundDark,
                                  minimumSize: const Size(0, 44),
                                ),
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _startWithdraw(user.walletBalance),
                                icon: const Icon(Icons.south_west_rounded,
                                    color: AppColors.textPrimaryDark, size: 16),
                                label: const Text(
                                  'Withdraw',
                                  style:
                                      TextStyle(color: AppColors.textPrimaryDark),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  side: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.24)),
                                  minimumSize: const Size(0, 44),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const Gap(28),

                  Text(
                    'Recent transactions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: inkPrimary,
                    ),
                  ),
                  const Gap(12),

                  transactionsAsync.when(
                    loading: () => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: accent),
                      ),
                    ),
                    error: (e, __) => Center(
                        child: Text('Failed to load transactions: $e')),
                    data: (txs) => txs.isEmpty
                        ? const EmptyStateWidget(
                            icon: Icons.receipt_long_outlined,
                            title: 'No transactions',
                            subtitle: 'Wallet credits and withdrawals appear here.',
                          )
                        : Column(
                            children: txs
                                .map((tx) => _buildTransactionTile(
                                      context: context,
                                      cardSurface: cardSurface,
                                      hairline: hairline,
                                      inkPrimary: inkPrimary,
                                      inkSecondary: inkSecondary,
                                      title: tx.description,
                                      subtitle:
                                          'Ref: ${tx.transactionReference ?? "N/A"}',
                                      amount: tx.type == 'CREDIT'
                                          ? '+₹${tx.amount}'
                                          : '-₹${tx.amount}',
                                      isCredit: tx.type == 'CREDIT',
                                    ))
                                .toList(),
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

  Widget _buildTransactionTile({
    required BuildContext context,
    required Color cardSurface,
    required Color hairline,
    required Color inkPrimary,
    required Color inkSecondary,
    required String title,
    required String subtitle,
    required String amount,
    required bool isCredit,
  }) {
    final pos = AppColors.positive(context);
    final neg = AppColors.negative(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (isCredit ? pos : neg).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Icon(
              isCredit
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              color: isCredit ? pos : neg,
              size: 18,
            ),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: inkPrimary,
                    fontSize: 14,
                  ),
                ),
                const Gap(4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: inkSecondary,
                    fontSize: 12,
                    fontFeatures: kTabularNums,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontFeatures: kTabularNums,
              fontSize: 14,
              color: isCredit ? pos : inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
