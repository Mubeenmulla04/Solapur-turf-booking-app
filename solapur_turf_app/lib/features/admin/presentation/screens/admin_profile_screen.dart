import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/admin_providers.dart';
import 'admin_audit_log_screen.dart';
import 'admin_help_support_screen.dart';
import 'admin_platform_settings_screen.dart';
import 'admin_push_notification_screen.dart';
import 'admin_revenue_analytics_screen.dart';
import 'admin_user_management_screen.dart';

class AdminProfileScreen extends ConsumerWidget {
  const AdminProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final statsAsync = ref.watch(adminPlatformStatsProvider);
    final user = authState.valueOrNull?.user;
    final fullName = user?.fullName ?? 'System Admin';
    final email = user?.email ?? 'admin@solapur.com';
    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'A';
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          backgroundColor: AppColors.canvas(context),
          foregroundColor: AppColors.inkPrimary(context),
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: canPop,
          title: Text(
            'Admin profile',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 18,
              color: AppColors.inkPrimary(context),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: AppColors.hairline(context)),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.hairline(context)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.hairline(context)),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent(context),
                      ),
                    ),
                  ),
                  const Gap(16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                fullName,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.inkPrimary(context),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Gap(8),
                            StatusChip(
                              label: 'Admin',
                              color: AppColors.accent(context),
                            ),
                          ],
                        ),
                        const Gap(4),
                        Text(
                          email,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.inkSecondary(context),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Gap(4),
                        Text(
                          'Super administrator · Full access',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Gap(24),
            Text(
              'Platform summary',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.inkSecondary(context),
              ),
            ),
            const Gap(12),
            statsAsync.when(
              loading: () => SizedBox(
                height: 88,
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.accent(context),
                    strokeWidth: 2,
                  ),
                ),
              ),
              error: (_, __) => const Row(
                children: [
                  Expanded(
                    child: _StatChip(
                      icon: Icons.group_outlined,
                      label: 'Total users',
                      value: '—',
                    ),
                  ),
                  Gap(12),
                  Expanded(
                    child: _StatChip(
                      icon: Icons.storefront_outlined,
                      label: 'Turf listings',
                      value: '—',
                    ),
                  ),
                  Gap(12),
                  Expanded(
                    child: _StatChip(
                      icon: Icons.confirmation_number_outlined,
                      label: 'Bookings',
                      value: '—',
                    ),
                  ),
                ],
              ),
              data: (stats) => Row(
                children: [
                  Expanded(
                    child: _StatChip(
                      icon: Icons.group_outlined,
                      label: 'Total users',
                      value: '${stats['totalUsers'] ?? 0}',
                    ),
                  ),
                  const Gap(12),
                  Expanded(
                    child: _StatChip(
                      icon: Icons.storefront_outlined,
                      label: 'Turf listings',
                      value: '${stats['totalTurfs'] ?? 0}',
                    ),
                  ),
                  const Gap(12),
                  Expanded(
                    child: _StatChip(
                      icon: Icons.confirmation_number_outlined,
                      label: 'Bookings',
                      value: '${stats['totalBookings'] ?? 0}',
                    ),
                  ),
                ],
              ),
            ),
            const Gap(24),
            Text(
              'Admin controls',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.inkSecondary(context),
              ),
            ),
            const Gap(12),
            _buildActionCard(
              context,
              icon: Icons.manage_accounts_outlined,
              title: 'User Management',
              subtitle: 'View, suspend, and manage all users',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AdminUserManagementScreen(),
                ),
              ),
            ),
            const Gap(12),
            _buildActionCard(
              context,
              icon: Icons.tune_rounded,
              title: 'Platform Settings',
              subtitle: 'Commission rates, limits, and configuration',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AdminPlatformSettingsScreen(),
                ),
              ),
            ),
            const Gap(12),
            _buildActionCard(
              context,
              icon: Icons.analytics_outlined,
              title: 'Revenue Analytics',
              subtitle: 'Monthly charts and financial KPIs',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AdminRevenueAnalyticsScreen(),
                ),
              ),
            ),
            const Gap(12),
            _buildActionCard(
              context,
              icon: Icons.notifications_active_outlined,
              title: 'Push Notifications',
              subtitle: 'Broadcast announcements to users and owners',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AdminPushNotificationScreen(),
                ),
              ),
            ),
            const Gap(24),
            Text(
              'Account',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.inkSecondary(context),
              ),
            ),
            const Gap(12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.hairline(context)),
              ),
              child: Column(
                children: [
                  _buildMenuTile(
                    context,
                    icon: Icons.lock_reset_rounded,
                    title: 'Change password',
                    onTap: () => _showChangePasswordDialog(context, ref),
                  ),
                  Divider(height: 1, color: AppColors.hairline(context)),
                  _buildMenuTile(
                    context,
                    icon: Icons.history_rounded,
                    title: 'Audit log',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminAuditLogScreen(),
                      ),
                    ),
                  ),
                  Divider(height: 1, color: AppColors.hairline(context)),
                  _buildMenuTile(
                    context,
                    icon: Icons.support_agent_rounded,
                    title: 'Help & support',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminHelpSupportScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Gap(24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(
                  color: AppColors.negative(context).withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Session control',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: AppColors.negative(context),
                      fontSize: 15,
                    ),
                  ),
                  const Gap(4),
                  Text(
                    'Signing out ends your administrator session immediately.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSecondary(context),
                    ),
                  ),
                  const Gap(16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        HapticFeedback.mediumImpact();
                        await ref
                            .read(authNotifierProvider.notifier)
                            .logout();
                      },
                      icon: const Icon(
                        Icons.power_settings_new_rounded,
                        size: 18,
                      ),
                      label: const Text(
                        'End admin session',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.negative(context),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppRadii.control),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Gap(16),
            Center(
              child: Text(
                'Solapur Turf Admin Panel v1.0.0',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.inkMuted(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context, WidgetRef ref) {
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool showCurrent = false;
    bool showNew = false;
    bool showConfirm = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.cardSurface(ctx),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.panel),
            ),
            title: Text(
              'Change password',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 18,
                color: AppColors.inkPrimary(ctx),
              ),
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: !showCurrent,
                    decoration: InputDecoration(
                      labelText: 'Current password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(showCurrent
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                        onPressed: () =>
                            setDialogState(() => showCurrent = !showCurrent),
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Required' : null,
                  ),
                  const Gap(12),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: !showNew,
                    decoration: InputDecoration(
                      labelText: 'New password',
                      prefixIcon: const Icon(Icons.lock_reset_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(showNew
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                        onPressed: () =>
                            setDialogState(() => showNew = !showNew),
                      ),
                    ),
                    validator: AppValidators.password,
                  ),
                  const Gap(12),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: !showConfirm,
                    decoration: InputDecoration(
                      labelText: 'Confirm new password',
                      prefixIcon:
                          const Icon(Icons.check_circle_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(showConfirm
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded),
                        onPressed: () =>
                            setDialogState(() => showConfirm = !showConfirm),
                      ),
                    ),
                    validator: (v) =>
                        v != newCtrl.text ? 'Passwords do not match' : null,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent(ctx),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final current = currentCtrl.text;
                  final next = newCtrl.text;
                  final confirm = confirmCtrl.text;
                  Navigator.pop(ctx);
                  try {
                    final dio = ref.read(apiClientProvider);
                    await dio.post('/users/me/change-password', data: {
                      'currentPassword': current,
                      'newPassword': next,
                      'confirmPassword': confirm,
                    });
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Row(
                            children: [
                              Icon(Icons.check_circle_outline_rounded,
                                  color: Colors.white, size: 18),
                              Gap(8),
                              Text('Password updated'),
                            ],
                          ),
                          backgroundColor: AppColors.positive(context),
                          behavior: SnackBarBehavior.floating,
                          margin: const EdgeInsets.all(16),
                        ),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Failed to change password. Check current password.',
                          ),
                          backgroundColor: AppColors.negative(context),
                          behavior: SnackBarBehavior.floating,
                          margin: const EdgeInsets.all(16),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Update'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    });
  }

  Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(icon, color: AppColors.accent(context), size: 20),
            ),
            const Gap(16),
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
                  const Gap(2),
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
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.inkMuted(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.raised(context),
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Icon(
          icon,
          color: AppColors.inkSecondary(context),
          size: 18,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: AppColors.inkPrimary(context),
          fontSize: 14,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: AppColors.inkMuted(context),
        size: 20,
      ),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.accent(context), size: 20),
          const Gap(8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.inkPrimary(context),
              fontFeatures: kTabularNums,
            ),
          ),
          const Gap(2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.inkSecondary(context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
