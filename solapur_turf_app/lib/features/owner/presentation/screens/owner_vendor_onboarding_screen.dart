import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../payment/data/repositories/cashfree_payment_repository.dart';
import '../../../payment/presentation/providers/cashfree_payment_provider.dart';

class OwnerVendorOnboardingScreen extends ConsumerStatefulWidget {
  const OwnerVendorOnboardingScreen({super.key});

  @override
  ConsumerState<OwnerVendorOnboardingScreen> createState() =>
      _OwnerVendorOnboardingScreenState();
}

class _OwnerVendorOnboardingScreenState
    extends ConsumerState<OwnerVendorOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _holderCtrl = TextEditingController();
  final _accountCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  bool _useBank = true;
  bool _submitting = false;

  @override
  void dispose() {
    _holderCtrl.dispose();
    _accountCtrl.dispose();
    _ifscCtrl.dispose();
    _upiCtrl.dispose();
    _panCtrl.dispose();
    _gstCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _submitting) return;
    setState(() => _submitting = true);
    try {
      await ref.read(cashfreePaymentRepositoryProvider).onboardOwnerVendor(
            accountHolderName: _holderCtrl.text.trim(),
            bankAccountNumber: _useBank ? _accountCtrl.text.trim() : null,
            ifscCode: _useBank ? _ifscCtrl.text.trim().toUpperCase() : null,
            upiVpa: !_useBank ? _upiCtrl.text.trim() : null,
            panNumber: _panCtrl.text.trim().toUpperCase(),
            gstNumber: _gstCtrl.text.trim().toUpperCase(),
          );
      ref.invalidate(ownerVendorStatusProvider);
      ref.invalidate(ownerEarningsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Cashfree Easy Split onboarding updated.'),
            backgroundColor: AppColors.positive(context),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Onboarding failed: $e'),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendorAsync = ref.watch(ownerVendorStatusProvider);
    final earningsAsync = ref.watch(ownerEarningsProvider);
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: const Text('Easy Split & Earnings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/owner/dashboard');
            }
          },
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: hairline),
        ),
      ),
      body: RefreshIndicator(
        color: accent,
        onRefresh: () async {
          ref.invalidate(ownerVendorStatusProvider);
          ref.invalidate(ownerEarningsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            earningsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const SizedBox.shrink(),
              data: (e) {
                final gross = double.tryParse(
                        (e['grossBookingAmount'] ?? 0).toString()) ??
                    0;
                final comm = double.tryParse(
                        (e['totalCommissionDeducted'] ?? 0).toString()) ??
                    0;
                final net = double.tryParse(
                        (e['netOwnerEarnings'] ?? 0).toString()) ??
                    0;
                final rate = e['effectiveCommissionPercentage'] ?? 3;
                return Container(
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
                        'Your Earnings Breakdown',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkPrimary(context),
                        ),
                      ),
                      const Gap(4),
                      Text(
                        'Current platform commission rate: $rate%',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSecondary(context),
                        ),
                      ),
                      const Gap(14),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricCol(
                              label: 'Gross Revenue',
                              value: AppFormatters.formatCurrency(gross),
                            ),
                          ),
                          Expanded(
                            child: _MetricCol(
                              label: 'Commission',
                              value: AppFormatters.formatCurrency(comm),
                            ),
                          ),
                          Expanded(
                            child: _MetricCol(
                              label: 'Net Share',
                              value: AppFormatters.formatCurrency(net),
                              highlight: accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const Gap(18),
            vendorAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => AppErrorWidget(
                message: 'Could not load Easy Split vendor status.',
                onRetry: () => ref.invalidate(ownerVendorStatusProvider),
              ),
              data: (v) {
                final eligible = v['eligibleForAutoSplit'] == true;
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(
                      color: eligible ? AppColors.positive(context) : hairline,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Cashfree Easy Split Vendor',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.inkPrimary(context),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: (eligible
                                      ? AppColors.positive(context)
                                      : AppColors.warning)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadii.tag),
                            ),
                            child: Text(
                              eligible ? 'AUTO-SPLIT READY' : 'SETUP / KYC REQUIRED',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: eligible
                                    ? AppColors.positive(context)
                                    : AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Gap(10),
                      _StatusLine(
                        label: 'Onboarding',
                        value: (v['onboardingStatus'] ?? 'NOT_STARTED').toString(),
                      ),
                      const Gap(4),
                      _StatusLine(
                        label: 'KYC Verification',
                        value: (v['kycStatus'] ?? 'NOT_SUBMITTED').toString(),
                      ),
                      const Gap(4),
                      _StatusLine(
                        label: 'Settlement Eligibility',
                        value: (v['settlementEligibility'] ?? 'NOT_ELIGIBLE')
                            .toString(),
                      ),
                      if (v['providerVendorId'] != null) ...[
                        const Gap(4),
                        _StatusLine(
                          label: 'Vendor ID',
                          value: v['providerVendorId'].toString(),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            const Gap(20),
            Form(
              key: _formKey,
              child: Container(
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
                      'Payout Account Setup',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkPrimary(context),
                      ),
                    ),
                    const Gap(10),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Bank + IFSC')),
                        ButtonSegment(value: false, label: Text('UPI VPA')),
                      ],
                      selected: {_useBank},
                      onSelectionChanged: (s) =>
                          setState(() => _useBank = s.first),
                    ),
                    const Gap(14),
                    AppTextField(
                      label: 'Account Holder Name',
                      hint: 'Registered beneficiary name',
                      controller: _holderCtrl,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Required'
                          : null,
                    ),
                    const Gap(12),
                    if (_useBank) ...[
                      AppTextField(
                        label: 'Bank Account Number',
                        hint: 'Enter bank account number',
                        controller: _accountCtrl,
                        keyboardType: TextInputType.number,
                        validator: (v) => (v == null || v.trim().length < 6)
                            ? 'Enter valid account number'
                            : null,
                      ),
                      const Gap(12),
                      AppTextField(
                        label: 'IFSC Code',
                        hint: 'e.g. HDFC0001234',
                        controller: _ifscCtrl,
                        textCapitalization: TextCapitalization.characters,
                        validator: (v) => (v == null || v.trim().length != 11)
                            ? 'Enter 11-character IFSC code'
                            : null,
                      ),
                    ] else ...[
                      AppTextField(
                        label: 'UPI ID (VPA)',
                        hint: 'e.g. arena@okaxis',
                        controller: _upiCtrl,
                        validator: (v) =>
                            (v == null || !v.contains('@'))
                                ? 'Enter valid UPI ID'
                                : null,
                      ),
                    ],
                    const Gap(12),
                    AppTextField(
                      label: 'PAN Number (for KYC)',
                      hint: 'ABCDE1234F',
                      controller: _panCtrl,
                      textCapitalization: TextCapitalization.characters,
                    ),
                    const Gap(12),
                    AppTextField(
                      label: 'GST Number (Optional)',
                      hint: '27ABCDE1234F1Z5',
                      controller: _gstCtrl,
                      textCapitalization: TextCapitalization.characters,
                    ),
                    const Gap(18),
                    AppButton(
                      label: 'Submit Easy Split Onboarding',
                      leadingIcon: Icons.verified_user_outlined,
                      isLoading: _submitting,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlight;
  const _MetricCol({required this.label, required this.value, this.highlight});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: AppColors.inkSecondary(context)),
        ),
        const Gap(4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFeatures: kTabularNums,
            color: highlight ?? AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  final String label;
  final String value;
  const _StatusLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: AppColors.inkSecondary(context)),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}
