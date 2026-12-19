import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import 'owner_analytics_screen.dart';
import 'owner_dynamic_pricing_screen.dart';
import 'owner_settlement_screen.dart';

final ownerStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final resList = await Future.wait([
      dio.get('/owners/me'),
      dio.get('/bookings/owner-stats'),
    ]);

    final meRes = resList[0];
    final statsRes = resList[1];

    if (meRes.data != null && meRes.data['data'] is Map) {
      final meData = meRes.data['data'] as Map<String, dynamic>;
      final statsData = statsRes.data['data'] as Map<String, dynamic>? ?? {};
      final turfIds = meData['turfIds'] as List?;

      return {
        'turfId': (turfIds != null && turfIds.isNotEmpty) ? turfIds.first : null,
        'todayRevenue': statsData['todayRevenue'] ?? 0,
        'weeklyRevenue': statsData['weeklyRevenue'] ?? 0,
        'occupancyRate': statsData['occupancyRate'] ?? 0,
        'pendingSettlements': statsData['pendingSettlements'] ?? 0,
        'subscriptionStatus': meData['subscriptionStatus'] ?? 'TRIAL',
        'trialEndsAt': meData['trialEndsAt'],
        'subscriptionExpiresAt': meData['subscriptionExpiresAt'],
      };
    }
    throw Exception('No data');
  } catch (e) {
    return {
      'todayRevenue': 0,
      'weeklyRevenue': 0,
      'occupancyRate': 0,
      'pendingSettlements': 0,
      'subscriptionStatus': 'TRIAL',
    };
  }
});

class OwnerDashboardScreen extends ConsumerStatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  ConsumerState<OwnerDashboardScreen> createState() =>
      _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends ConsumerState<OwnerDashboardScreen> {
  late Razorpay _razorpay;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post('/owners/me/renew', data: {
        'razorpayPaymentId': response.paymentId,
        'razorpayOrderId': response.orderId,
        'razorpaySignature': response.signature,
      });
      ref.invalidate(ownerStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Subscription renewed. Listings are active.'),
            backgroundColor: AppColors.positive(context),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Activation failed: $e'),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment failed: ${response.message}'),
          backgroundColor: AppColors.negative(context),
        ),
      );
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {}

  Future<void> _openSubscriptionPayment() async {
    try {
      final dio = ref.read(apiClientProvider);
      final res = await dio.post('/owners/me/subscription/order');
      final data = res.data['data'] as Map<String, dynamic>;
      final options = {
        'key': data['keyId'] ?? 'rzp_test_1DP5mmOlF5G5ag',
        'amount': data['amount'] ?? 69900,
        'name': 'Solapur Turf Platform',
        'description': 'Monthly Subscription — ₹699/month',
        'order_id': data['orderId'],
        'prefill': {'contact': '', 'email': ''},
        'theme': {'color': '#0E7C61'},
      };
      _razorpay.open(options);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not initiate payment: $e'),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(ownerStatsProvider);
    final authState = ref.watch(authNotifierProvider);
    final ownerName =
        authState.valueOrNull?.user?.fullName.split(' ').first ?? 'Partner';

    final canvas = AppColors.canvas(context);
    final cardSurface = AppColors.cardSurface(context);
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final neg = AppColors.negative(context);
    final pos = AppColors.positive(context);

    if (statsAsync.valueOrNull != null) {
      final stats = statsAsync.valueOrNull!;
      final subStatus = stats['subscriptionStatus'] ?? 'TRIAL';

      if (subStatus == 'EXPIRED') {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppColors.overlayStyle(context),
          child: Scaffold(
            backgroundColor: canvas,
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: neg.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadii.panel),
                        border: Border.all(color: neg.withValues(alpha: 0.25)),
                      ),
                      child: Icon(Icons.block_rounded, size: 28, color: neg),
                    ),
                    const Gap(20),
                    Text(
                      'Subscription expired',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: inkPrimary,
                      ),
                    ),
                    const Gap(8),
                    Text(
                      'Renew your monthly plan to keep your turfs visible for new bookings.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: inkSecondary,
                        height: 1.45,
                      ),
                    ),
                    const Gap(24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardSurface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: hairline),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Monthly plan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: inkPrimary,
                            ),
                          ),
                          Text(
                            '₹699 / month',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularNums,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Gap(24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _openSubscriptionPayment,
                        child: const Text('Renew Subscription (₹699)'),
                      ),
                    ),
                    const Gap(12),
                    TextButton(
                      onPressed: () {
                        ref.read(authNotifierProvider.notifier).logout();
                        context.go('/auth/login');
                      },
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: canvas,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(ownerStatsProvider),
            color: accent,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Owner portal · $ownerName',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: accent,
                          ),
                        ),
                        const Gap(4),
                        Text(
                          'Owner dashboard',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (statsAsync.valueOrNull != null)
                  _buildTrialBanner(context, ref, statsAsync.valueOrNull!),

                const SliverToBoxAdapter(child: Gap(12)),

                // KPI Cards
                SliverToBoxAdapter(
                  child: statsAsync.when(
                    loading: () => SizedBox(
                      height: 136,
                      child: Center(
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: accent),
                      ),
                    ),
                    error: (_, __) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: hairline),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded,
                                color: neg, size: 18),
                            const Gap(10),
                            Expanded(
                              child: Text(
                                'Could not load owner stats',
                                style: TextStyle(
                                    fontSize: 13, color: inkSecondary),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(ownerStatsProvider),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (stats) => SizedBox(
                      height: 136,
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        scrollDirection: Axis.horizontal,
                        children: [
                          _KPIHeroCard(
                            title: "Today's revenue",
                            value: AppFormatters.formatCurrency(
                              stats['todayRevenue']?.toDouble() ?? 0,
                            ),
                            caption: 'Confirmed today',
                            icon: Icons.currency_rupee_rounded,
                            color: pos,
                          ),
                          const Gap(12),
                          _KPIHeroCard(
                            title: 'Occupancy rate',
                            value: "${stats['occupancyRate'] ?? 0}%",
                            caption: 'Active slot fill',
                            icon: Icons.data_usage_rounded,
                            color: accent,
                          ),
                          const Gap(12),
                          _KPIHeroCard(
                            title: 'Pending settlements',
                            value: (stats['pendingSettlements'] ?? 0).toString(),
                            caption: 'Awaiting payout',
                            icon: Icons.account_balance_outlined,
                            color: AppColors.warning,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: Gap(28)),

                // Operations Menu
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Operations',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                        const Gap(12),
                        Container(
                          decoration: BoxDecoration(
                            color: cardSurface,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(color: hairline),
                          ),
                          child: Column(
                            children: [
                              _QuickActionTile(
                                icon: Icons.stadium_outlined,
                                title: 'Manage Turfs',
                                subtitle: 'Update listings, hours, and photos',
                                iconColor: accent,
                                onTap: () => context.push('/owner/turfs'),
                              ),
                              Divider(height: 1, indent: 64, color: hairline),
                              _QuickActionTile(
                                icon: Icons.book_online_outlined,
                                title: 'Manage Bookings',
                                subtitle: 'Review and manage scheduled slots',
                                iconColor: accent,
                                onTap: () => context.push('/owner/bookings'),
                              ),
                              Divider(height: 1, indent: 64, color: hairline),
                              _QuickActionTile(
                                icon: Icons.edit_calendar_outlined,
                                title: 'Dynamic Pricing',
                                subtitle: 'Configure peak and weekend multipliers',
                                iconColor: AppColors.warning,
                                onTap: () {
                                  final turfId =
                                      statsAsync.valueOrNull?['turfId'];
                                  if (turfId != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            OwnerDynamicPricingScreen(
                                                turfId: turfId),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'No turf associated with this account'),
                                      ),
                                    );
                                  }
                                },
                              ),
                              Divider(height: 1, indent: 64, color: hairline),
                              _QuickActionTile(
                                icon: Icons.bar_chart_rounded,
                                title: 'Revenue Analytics',
                                subtitle: 'Top slots, sports, and 7-day trend',
                                iconColor: accent,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const OwnerAnalyticsScreen(),
                                  ),
                                ),
                              ),
                              Divider(height: 1, indent: 64, color: hairline),
                              _QuickActionTile(
                                icon: Icons.account_balance_outlined,
                                title: 'Payout Settlements',
                                subtitle: 'Pending and processed payout ledger',
                                iconColor: accent,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const OwnerSettlementScreen(),
                                  ),
                                ),
                              ),
                              Divider(height: 1, indent: 64, color: hairline),
                              _QuickActionTile(
                                icon: Icons.verified_user_outlined,
                                title: 'Easy Split & Earnings',
                                subtitle:
                                    'Cashfree vendor KYC, commission & net share',
                                iconColor: accent,
                                onTap: () =>
                                    context.push('/owner/cashfree-onboarding'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: Gap(24)),

                // Register Turf & Host Tournament Cards
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        _FeatureActionCard(
                          icon: Icons.stadium_outlined,
                          title: 'List New Turf',
                          subtitle:
                              'Register a pitch with operating hours, photos, and hourly rates.',
                          actionLabel: 'Register Property',
                          isPrimary: true,
                          onTap: () => context.push('/owner/turfs/create'),
                        ),
                        const Gap(12),
                        _FeatureActionCard(
                          icon: Icons.emoji_events_outlined,
                          title: 'Host a Tournament',
                          subtitle:
                              'Set brackets, dates, team caps, and entry fees for local events.',
                          actionLabel: 'Create Event',
                          isPrimary: false,
                          onTap: () =>
                              context.push('/owner/tournaments/create'),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: Gap(28)),

                // Analytics & Slot Blocking Shortcuts
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Schedule and reports',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: inkPrimary,
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const OwnerAnalyticsScreen(),
                                ),
                              ),
                              child: const Text('Full report'),
                            ),
                          ],
                        ),
                        const Gap(8),
                        _ShortcutRowCard(
                          icon: Icons.bar_chart_rounded,
                          iconColor: accent,
                          title: 'View Full Analytics',
                          subtitle: '7-day demand, top slots, and sport share',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const OwnerAnalyticsScreen(),
                            ),
                          ),
                        ),
                        const Gap(12),
                        _ShortcutRowCard(
                          icon: Icons.calendar_month_outlined,
                          iconColor: AppColors.warning,
                          title: 'Slot Calendar & Blocking',
                          subtitle:
                              'Block maintenance windows or review hourly slots',
                          onTap: () => context.push('/owner/slots'),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: Gap(40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrialBanner(
      BuildContext context, WidgetRef ref, Map<String, dynamic> stats) {
    final subStatus = stats['subscriptionStatus'] ?? 'TRIAL';
    final trialEndsAtStr = stats['trialEndsAt'];
    if (subStatus != 'TRIAL' || trialEndsAtStr == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    try {
      final trialEndsAt = DateTime.parse(trialEndsAtStr);
      final daysLeft = trialEndsAt.difference(DateTime.now()).inDays;
      if (daysLeft < 0 || daysLeft > 10) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }

      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadii.control),
              border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: AppColors.warning, size: 18),
                const Gap(12),
                Expanded(
                  child: Text(
                    'Free trial ends in $daysLeft days.',
                    style: TextStyle(
                      fontSize: 13,
                      fontFeatures: kTabularNums,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _openSubscriptionPayment,
                  child: const Text('Activate'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
  }
}

class _KPIHeroCard extends StatelessWidget {
  final String title;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;

  const _KPIHeroCard({
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 216,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              Icon(icon, color: AppColors.inkMuted(context), size: 18),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w500,
              fontFeatures: kTabularNums,
              color: color,
            ),
          ),
          Text(
            caption,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.inkMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: AppColors.inkMuted(context)),
          ],
        ),
      ),
    );
  }
}

class _FeatureActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final bool isPrimary;
  final VoidCallback onTap;

  const _FeatureActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return Container(
      decoration: BoxDecoration(
        color: isPrimary
            ? AppColors.accentSoft(context)
            : AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: isPrimary
              ? accent.withValues(alpha: 0.35)
              : AppColors.hairline(context),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isPrimary ? accent : AppColors.raised(context),
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Icon(
                  icon,
                  color: isPrimary
                      ? (AppColors.isDark(context)
                          ? AppColors.backgroundDark
                          : Colors.white)
                      : accent,
                  size: 20,
                ),
              ),
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: inkPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Gap(4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: inkSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const Gap(8),
                    Row(
                      children: [
                        Text(
                          actionLabel,
                          style: TextStyle(
                            color: accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Gap(4),
                        Icon(Icons.arrow_forward_rounded,
                            color: accent, size: 16),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutRowCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShortcutRowCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: AppColors.inkMuted(context)),
          ],
        ),
      ),
    );
  }
}
