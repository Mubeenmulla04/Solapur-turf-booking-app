import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/profile_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final authUser = authState.valueOrNull?.user;
    final profileAsync = ref.watch(userProfileProvider);
    final user = profileAsync.valueOrNull ?? authUser;
    final appTheme = ref.watch(themeProvider);

    final fullName = user?.fullName ?? 'Guest User';
    final email = user?.email ?? 'Not provided';
    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : '?';

    final canvas = AppColors.canvas(context);
    final cardSurface = AppColors.cardSurface(context);
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final neg = AppColors.negative(context);

    return Scaffold(
      backgroundColor: canvas,
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
        children: [
          // Identity Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: hairline),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.accentSoft(context),
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w500,
                      color: accent,
                    ),
                  ),
                ),
                const Gap(16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullName,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: inkPrimary,
                        ),
                      ),
                      const Gap(4),
                      Text(
                        email,
                        style: TextStyle(fontSize: 13, color: inkSecondary),
                      ),
                      if (user?.phone != null && user!.phone!.isNotEmpty) ...[
                        const Gap(4),
                        Text(
                          user.phone!,
                          style: TextStyle(
                            fontSize: 12,
                            fontFeatures: kTabularNums,
                            color: inkMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Gap(16),

          // Quick Stats Row
          Row(
            children: [
              Expanded(
                child: _buildQuickStatCard(
                  context: context,
                  title: 'Wallet',
                  value: '₹${user?.walletBalance.toStringAsFixed(0) ?? "0"}',
                  icon: Icons.account_balance_wallet_outlined,
                  iconColor: accent,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/user/wallet');
                  },
                ),
              ),
              const Gap(12),
              Expanded(
                child: _buildQuickStatCard(
                  context: context,
                  title: 'Loyalty points',
                  value: '${user?.loyaltyPoints ?? 0}',
                  icon: Icons.stars_outlined,
                  iconColor: AppColors.warning,
                  onTap: () =>
                      _showLoyaltyInfo(context, user?.loyaltyPoints ?? 0),
                ),
              ),
            ],
          ),

          const Gap(28),

          _buildSectionHeader(context, 'Preferences'),
          _buildSettingsCard(
            context: context,
            children: [
              _buildListTile(
                context: context,
                title: 'Favorite sports',
                subtitle: user?.favoriteSports?.isNotEmpty == true
                    ? user!.favoriteSports!
                    : 'Not set',
                icon: Icons.sports_soccer_outlined,
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push('/user/preferences');
                },
              ),
              _buildDivider(context),
              _buildListTile(
                context: context,
                title: 'Preferred time slots',
                subtitle: user?.preferredTimeSlots?.isNotEmpty == true
                    ? user!.preferredTimeSlots!
                    : 'Not set',
                icon: Icons.access_time_rounded,
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push('/user/preferences');
                },
              ),
            ],
          ),

          const Gap(24),

          _buildSectionHeader(context, 'Account settings'),
          _buildSettingsCard(
            context: context,
            children: [
              _buildListTile(
                context: context,
                title: 'Edit profile',
                subtitle: 'Update name, phone and password',
                icon: Icons.manage_accounts_outlined,
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push('/user/edit-profile');
                },
              ),
              _buildDivider(context),
              _buildListTile(
                context: context,
                title: 'Refunds and claims',
                subtitle: 'Track cancelled booking refunds',
                icon: Icons.currency_rupee_rounded,
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push('/user/refunds');
                },
              ),
              _buildDivider(context),
              _buildListTile(
                context: context,
                title: 'Active sessions',
                subtitle: 'View and revoke device sessions',
                icon: Icons.devices_outlined,
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push('/user/sessions');
                },
              ),
              _buildDivider(context),
              _buildListTile(
                context: context,
                title: 'Theme and display',
                subtitle: appTheme == ThemeMode.system
                    ? 'System default'
                    : appTheme == ThemeMode.dark
                        ? 'Dark mode'
                        : 'Light mode',
                icon: Icons.dark_mode_outlined,
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push('/user/theme');
                },
              ),
            ],
          ),

          const Gap(28),

          OutlinedButton.icon(
            onPressed: () {
              HapticFeedback.heavyImpact();
              ref.read(authNotifierProvider.notifier).logout();
            },
            icon: Icon(Icons.power_settings_new_rounded, size: 18, color: neg),
            label: Text('Log Out', style: TextStyle(color: neg)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: neg.withValues(alpha: 0.45)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStatCard({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 20),
            const Gap(12),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w500,
                fontFeatures: kTabularNums,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(4),
            Text(
              title,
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

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.inkSecondary(context),
        ),
      ),
    );
  }

  Widget _buildSettingsCard({
    required BuildContext context,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildListTile({
    required BuildContext context,
    required String title,
    String? subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.raised(context),
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Icon(icon, size: 18, color: AppColors.accent(context)),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.inkPrimary(context),
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSecondary(context),
              ),
            )
          : null,
      trailing:
          Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted(context)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
    );
  }

  void _showLoyaltyInfo(BuildContext context, int points) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.canvas(ctx),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.panel),
          ),
          border: Border(top: BorderSide(color: AppColors.hairline(ctx))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Loyalty rewards',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(ctx),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: Icon(Icons.close_rounded,
                      size: 20, color: AppColors.inkMuted(ctx)),
                ),
              ],
            ),
            const Gap(20),
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: const Icon(Icons.stars_rounded,
                      color: AppColors.warning, size: 28),
                ),
                const Gap(16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$points',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        fontFeatures: kTabularNums,
                        color: AppColors.inkPrimary(ctx),
                      ),
                    ),
                    Text(
                      'Points earned',
                      style: TextStyle(
                        color: AppColors.inkSecondary(ctx),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Gap(24),
            Text(
              'How points work',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.inkSecondary(ctx),
              ),
            ),
            const Gap(12),
            _buildLoyaltyRule(
              ctx,
              Icons.sports_soccer_outlined,
              'Play and earn',
              'Earn 1 point for every ₹10 spent on confirmed bookings.',
            ),
            const Gap(12),
            _buildLoyaltyRule(
              ctx,
              Icons.confirmation_number_outlined,
              'Redeem rewards',
              'Apply earned points for discounts on eligible bookings.',
            ),
            const Gap(24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ),
            const Gap(8),
          ],
        ),
      ),
    );
  }

  Widget _buildLoyaltyRule(
      BuildContext context, IconData icon, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.accent(context)),
        const Gap(12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              const Gap(4),
              Text(
                desc,
                style: TextStyle(
                  color: AppColors.inkSecondary(context),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 60),
      child: Divider(height: 1, color: AppColors.hairline(context)),
    );
  }
}
