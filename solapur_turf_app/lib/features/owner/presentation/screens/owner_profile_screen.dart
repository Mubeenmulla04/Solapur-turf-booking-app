import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final _ownerProfileProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/owners/me');
    if (res.data != null && res.data['data'] is Map) {
      return res.data['data'] as Map<String, dynamic>;
    }
    return {};
  } catch (_) {
    return {};
  }
});

class OwnerProfileScreen extends ConsumerWidget {
  const OwnerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final user = authState.valueOrNull?.user;
    final ownerProfile = ref.watch(_ownerProfileProvider);

    final fullName = user?.fullName ?? 'Owner';
    final email = user?.email ?? '';
    final initials = fullName
        .split(' ')
        .map((w) => w.isNotEmpty ? w[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    final canvas = AppColors.canvas(context);
    final cardSurface = AppColors.cardSurface(context);
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final neg = AppColors.negative(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: canvas,
        appBar: AppBar(title: const Text('Partner profile')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 80),
          children: [
            // Partner Identity Card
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
                      initials,
                      style: TextStyle(
                        fontSize: 20,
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
                        Row(
                          children: [
                            Icon(Icons.verified_outlined,
                                size: 14, color: accent),
                            const Gap(4),
                            Text(
                              'Turf Partner',
                              style: TextStyle(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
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

            const Gap(16),

            // Business Info Card
            ownerProfile.when(
              loading: () => SizedBox(
                height: 100,
                child: Center(
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: accent),
                ),
              ),
              error: (_, __) => const _BusinessInfoCard(profile: {}),
              data: (profile) => InkWell(
                onTap: () => _showEditDialog(
                  context,
                  ref,
                  'businessName',
                  'Business Name',
                  profile['businessName']?.toString() ?? '',
                  TextInputType.text,
                ),
                borderRadius: BorderRadius.circular(AppRadii.card),
                child: _BusinessInfoCard(profile: profile),
              ),
            ),

            const Gap(24),

            const _SectionLabel('Location and address'),
            _SettingsTile(
              icon: Icons.location_on_outlined,
              title: 'Office address',
              subtitle:
                  ownerProfile.valueOrNull?['addressLine1']?.toString() ??
                      'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'addressLine1',
                'Address Line 1',
                ownerProfile.valueOrNull?['addressLine1']?.toString() ?? '',
                TextInputType.streetAddress,
              ),
            ),
            _SettingsTile(
              icon: Icons.add_location_outlined,
              title: 'Secondary address',
              subtitle:
                  ownerProfile.valueOrNull?['addressLine2']?.toString() ??
                      'Optional',
              onTap: () => _showEditDialog(
                context,
                ref,
                'addressLine2',
                'Address Line 2 (Optional)',
                ownerProfile.valueOrNull?['addressLine2']?.toString() ?? '',
                TextInputType.streetAddress,
              ),
            ),
            _SettingsTile(
              icon: Icons.location_city_outlined,
              title: 'City',
              subtitle:
                  ownerProfile.valueOrNull?['city']?.toString() ?? 'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'city',
                'City',
                ownerProfile.valueOrNull?['city']?.toString() ?? '',
                TextInputType.text,
              ),
            ),
            _SettingsTile(
              icon: Icons.map_outlined,
              title: 'State',
              subtitle:
                  ownerProfile.valueOrNull?['state']?.toString() ?? 'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'state',
                'State',
                ownerProfile.valueOrNull?['state']?.toString() ?? '',
                TextInputType.text,
              ),
            ),
            _SettingsTile(
              icon: Icons.pin_drop_outlined,
              title: 'Pin code',
              subtitle:
                  ownerProfile.valueOrNull?['pinCode']?.toString() ?? 'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'pinCode',
                'Pin Code',
                ownerProfile.valueOrNull?['pinCode']?.toString() ?? '',
                TextInputType.number,
              ),
            ),

            const Gap(24),

            const _SectionLabel('Account settings'),
            _SettingsTile(
              icon: Icons.email_outlined,
              title: 'Email address',
              subtitle: email,
              onTap: null,
              trailing: const SizedBox.shrink(),
            ),
            _SettingsTile(
              icon: Icons.phone_outlined,
              title: 'Contact number',
              subtitle:
                  ownerProfile.valueOrNull?['contactNumber']?.toString() ??
                      'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'contactNumber',
                'Contact Number',
                ownerProfile.valueOrNull?['contactNumber']?.toString() ?? '',
                TextInputType.phone,
              ),
            ),

            const Gap(24),

            const _SectionLabel('Banking and settlements'),
            _SettingsTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'UPI ID',
              subtitle: _mask(ownerProfile.valueOrNull?['upiId']?.toString()),
              onTap: () => _showEditDialog(
                context,
                ref,
                'upiId',
                'UPI ID',
                ownerProfile.valueOrNull?['upiId']?.toString() ?? '',
                TextInputType.emailAddress,
              ),
            ),
            _SettingsTile(
              icon: Icons.account_balance_outlined,
              title: 'Bank account',
              subtitle: _maskAccount(
                  ownerProfile.valueOrNull?['bankAccountNumber']?.toString()),
              onTap: () => _showEditDialog(
                context,
                ref,
                'bankAccountNumber',
                'Bank Account Number',
                ownerProfile.valueOrNull?['bankAccountNumber']?.toString() ??
                    '',
                TextInputType.number,
              ),
            ),
            _SettingsTile(
              icon: Icons.vpn_key_outlined,
              title: 'IFSC code',
              subtitle:
                  ownerProfile.valueOrNull?['ifscCode']?.toString() ?? 'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'ifscCode',
                'IFSC Code',
                ownerProfile.valueOrNull?['ifscCode']?.toString() ?? '',
                TextInputType.text,
              ),
            ),
            _SettingsTile(
              icon: Icons.percent_rounded,
              title: 'GST number',
              subtitle: ownerProfile.valueOrNull?['gstNumber']?.toString() ??
                  'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'gstNumber',
                'GST Number',
                ownerProfile.valueOrNull?['gstNumber']?.toString() ?? '',
                TextInputType.text,
              ),
            ),
            _SettingsTile(
              icon: Icons.badge_outlined,
              title: 'PAN number',
              subtitle: ownerProfile.valueOrNull?['panNumber']?.toString() ??
                  'Not set',
              onTap: () => _showEditDialog(
                context,
                ref,
                'panNumber',
                'PAN Number',
                ownerProfile.valueOrNull?['panNumber']?.toString() ?? '',
                TextInputType.text,
              ),
            ),
            _SettingsTile(
              icon: Icons.currency_rupee_rounded,
              title: 'Total earnings',
              subtitle:
                  '₹${ownerProfile.valueOrNull?['totalEarnings'] ?? '0'}',
              onTap: null,
              trailing: const SizedBox.shrink(),
            ),
            _SettingsTile(
              icon: Icons.pending_outlined,
              title: 'Pending settlement',
              subtitle:
                  '₹${ownerProfile.valueOrNull?['pendingSettlement'] ?? '0'}',
              onTap: null,
              trailing: const SizedBox.shrink(),
            ),

            const Gap(24),

            const _SectionLabel('Verification status'),
            _VerificationBanner(
              status:
                  ownerProfile.valueOrNull?['verificationStatus']?.toString() ??
                      'PENDING',
            ),
            const Gap(12),
            _KycDocumentsCard(
              profile: ownerProfile.valueOrNull ?? {},
              onUpload: (type) => _uploadDocument(context, ref, type),
              onView: (path) => _viewDocument(context, path),
            ),

            const Gap(24),

            const _SectionLabel('Support and terms'),
            _SettingsTile(
              icon: Icons.contact_support_outlined,
              title: 'Platform support',
              subtitle: 'Partner help and escalation contact',
              onTap: () => _showInfoDialog(
                context,
                title: 'Partner Support',
                body:
                    'Support Email: support@solapurturf.local\nHours: Mon–Sun, 7:00 AM – 10:00 PM IST\n\nFor settlement inquiries or KYC document updates, copy the support email below.',
                copyText: 'support@solapurturf.local',
                copyLabel: 'Copy Support Email',
              ),
            ),
            _SettingsTile(
              icon: Icons.description_outlined,
              title: 'Service agreement',
              subtitle: 'Partner terms and payout schedule',
              onTap: () => _showInfoDialog(
                context,
                title: 'Partner Service Agreement',
                body:
                    '1. Bookings use 100% online payment at checkout.\n2. Platform commission is deducted per confirmed booking based on current settings.\n3. Settlements are calculated on completed bookings minus refunds.',
              ),
            ),
            _SettingsTile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privacy policy',
              subtitle: 'How owner and player data is protected',
              onTap: () => _showInfoDialog(
                context,
                title: 'Privacy and Data Protection',
                body:
                    'KYC documents and payout details are transmitted over TLS and restricted to authorized administrators for owner verification and settlements.',
              ),
            ),

            const Gap(24),

            const _SectionLabel('Account actions'),
            _SettingsTile(
              icon: Icons.storefront_outlined,
              title: 'Manage turf visibility',
              subtitle: 'Activate or pause individual turfs',
              iconColor: AppColors.warning,
              onTap: () => context.push('/owner/turfs'),
            ),
            _SettingsTile(
              icon: Icons.delete_forever_outlined,
              title: 'Request account deletion',
              subtitle: 'Submit closure request after settlements clear',
              iconColor: neg,
              onTap: () => _showInfoDialog(
                context,
                title: 'Account Closure Request',
                body:
                    'Owner accounts with booking or settlement history cannot be deleted automatically for audit compliance. Pause your turfs once payouts settle and contact support@solapurturf.local.',
                copyText: 'support@solapurturf.local',
                copyLabel: 'Copy Support Email',
              ),
            ),

            const Gap(24),

            OutlinedButton.icon(
              onPressed: () async {
                HapticFeedback.heavyImpact();
                await ref.read(authNotifierProvider.notifier).logout();
                if (context.mounted) context.go('/auth/login');
              },
              icon: Icon(Icons.power_settings_new_rounded, size: 18, color: neg),
              label: Text('Log Out', style: TextStyle(color: neg)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: neg.withValues(alpha: 0.45)),
              ),
            ),
            if (inkSecondary != inkPrimary) const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  void _showInfoDialog(
    BuildContext context, {
    required String title,
    required String body,
    String? copyText,
    String? copyLabel,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body, style: const TextStyle(height: 1.45)),
        actions: [
          if (copyText != null)
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: copyText));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$copyText copied to clipboard')),
                );
              },
              child: Text(copyLabel ?? 'Copy'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadDocument(
      BuildContext context, WidgetRef ref, String docType) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
          source: ImageSource.gallery, imageQuality: 85);
      if (pickedFile == null) return;

      final dio = ref.read(apiClientProvider);
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(pickedFile.path,
            filename: pickedFile.path.split('/').last),
        'documentType': docType,
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                ),
                Gap(12),
                Text('Uploading document'),
              ],
            ),
            duration: Duration(seconds: 1),
          ),
        );
      }

      await dio.post('/owners/me/documents', data: formData);
      ref.invalidate(_ownerProfileProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Document uploaded'),
            backgroundColor: AppColors.positive(context),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: AppColors.negative(context),
          ),
        );
      }
    }
  }

  void _viewDocument(BuildContext context, String relativeUrl) {
    if (relativeUrl.isEmpty) return;
    final baseDomain = AppConstants.apiBaseUrl.replaceAll('/api', '');
    final fullUrl =
        relativeUrl.startsWith('http') ? relativeUrl : '$baseDomain$relativeUrl';

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: InteractiveViewer(
                child: Image.network(
                  fullUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const SizedBox(
                      height: 300,
                      child: Center(
                          child: CircularProgressIndicator(color: Colors.white)),
                    );
                  },
                  errorBuilder: (c, e, s) => Container(
                    height: 200,
                    color: Colors.white,
                    alignment: Alignment.center,
                    child: Text(
                      'Failed to load document preview',
                      style: TextStyle(color: AppColors.negative(context)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _mask(String? value) {
    if (value == null || value.isEmpty) return 'Not set';
    if (value.length <= 4) return value;
    return '${value.substring(0, 3)}${'*' * (value.length - 4)}${value.substring(value.length - 2)}';
  }

  String _maskAccount(String? value) {
    if (value == null || value.isEmpty) return 'Not set';
    if (value.length <= 4) return value;
    return '****${value.substring(value.length - 4)}';
  }

  void _showEditDialog(
    BuildContext context,
    WidgetRef ref,
    String fieldKey,
    String label,
    String initialValue,
    TextInputType keyboardType,
  ) {
    final ctrl = TextEditingController(text: initialValue);
    var isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (c, setState) {
        return Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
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
              Text(
                'Edit $label',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(ctx),
                ),
              ),
              const Gap(16),
              TextField(
                controller: ctrl,
                keyboardType: keyboardType,
                decoration: InputDecoration(labelText: label),
                autofocus: true,
              ),
              const Gap(20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          if (ctrl.text.isEmpty) return;
                          setState(() => isLoading = true);
                          try {
                            HapticFeedback.lightImpact();
                            final dio = ref.read(apiClientProvider);
                            await dio.put('/owners/me',
                                data: {fieldKey: ctrl.text.trim()});
                            ref.invalidate(_ownerProfileProvider);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('$label updated'),
                                  backgroundColor: AppColors.positive(context),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('Failed to update'),
                                  backgroundColor: AppColors.negative(context),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } finally {
                            if (ctx.mounted) setState(() => isLoading = false);
                          }
                        },
                  child: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Save Changes'),
                ),
              ),
            ],
          ),
        );
      }),
    ).whenComplete(ctrl.dispose);
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.inkSecondary(context),
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? iconColor;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.raised(context),
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          child: Icon(icon, size: 18, color: iconColor ?? accent),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.inkPrimary(context),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            fontFeatures: kTabularNums,
            color: AppColors.inkSecondary(context),
          ),
        ),
        trailing: onTap != null
            ? (trailing ??
                Icon(Icons.chevron_right_rounded,
                    color: AppColors.inkMuted(context), size: 20))
            : null,
      ),
    );
  }
}

class _BusinessInfoCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  const _BusinessInfoCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.business_outlined, color: accent, size: 18),
              const Gap(8),
              Expanded(
                child: Text(
                  profile['businessName']?.toString() ?? 'Your Business',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
              ),
              Icon(Icons.edit_outlined, color: accent, size: 16),
            ],
          ),
          const Gap(8),
          Text(
            '${profile['addressLine1'] ?? 'Set Address'}, ${profile['city'] ?? 'Set City'}, ${profile['state'] ?? 'Set State'} - ${profile['pinCode'] ?? 'Set Pin'}',
            style: TextStyle(
              fontSize: 13,
              fontFeatures: kTabularNums,
              color: AppColors.inkSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationBanner extends StatelessWidget {
  final String status;
  const _VerificationBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    final statusStr = status.toUpperCase();
    final isVerified = statusStr == 'VERIFIED' || statusStr == 'APPROVED';
    final isPending = statusStr == 'PENDING';

    final color = isVerified
        ? AppColors.positive(context)
        : isPending
            ? AppColors.warning
            : AppColors.negative(context);
    final icon = isVerified
        ? Icons.verified_outlined
        : isPending
            ? Icons.hourglass_empty_rounded
            : Icons.cancel_outlined;
    final message = isVerified
        ? 'Account verified and approved'
        : isPending
            ? 'Verification under review (24–48 hours)'
            : 'Verification rejected. Contact support.';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusStr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
                const Gap(4),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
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

class _KycDocumentsCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  final Function(String) onUpload;
  final Function(String) onView;

  const _KycDocumentsCard({
    required this.profile,
    required this.onUpload,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final docs =
        profile['verificationDocuments'] as Map<String, dynamic>? ?? {};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KYC documents',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.inkPrimary(context),
            ),
          ),
          const Gap(16),
          _buildDocRow(
              context, 'panDoc', 'PAN Card (Front)', docs['panDoc']?.toString()),
          const Gap(12),
          _buildDocRow(context, 'gstDoc', 'GST Certificate',
              docs['gstDoc']?.toString()),
          const Gap(12),
          _buildDocRow(context, 'leaseDoc', 'Lease/Ownership Agreement',
              docs['leaseDoc']?.toString()),
        ],
      ),
    );
  }

  Widget _buildDocRow(
      BuildContext context, String key, String label, String? url) {
    final isUploaded = url != null && url.isNotEmpty;
    final pos = AppColors.positive(context);
    final accent = AppColors.accent(context);

    return Row(
      children: [
        Icon(
          isUploaded
              ? Icons.check_circle_outline_rounded
              : Icons.pending_actions_outlined,
          color: isUploaded ? pos : AppColors.inkMuted(context),
          size: 18,
        ),
        const Gap(12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              Text(
                isUploaded ? 'Uploaded' : 'Not uploaded',
                style: TextStyle(
                  fontSize: 12,
                  color: isUploaded ? pos : AppColors.inkSecondary(context),
                ),
              ),
            ],
          ),
        ),
        if (isUploaded) ...[
          IconButton(
            icon: Icon(Icons.visibility_outlined, color: accent, size: 18),
            tooltip: 'View document',
            onPressed: () => onView(url),
          ),
          IconButton(
            icon: Icon(Icons.refresh_rounded,
                color: AppColors.inkSecondary(context), size: 18),
            tooltip: 'Re-upload',
            onPressed: () => onUpload(key),
          ),
        ] else
          FilledButton(
            onPressed: () => onUpload(key),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Upload', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}
