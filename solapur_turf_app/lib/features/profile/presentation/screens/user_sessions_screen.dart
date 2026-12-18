import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class UserSessionsScreen extends ConsumerWidget {
  const UserSessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neg = AppColors.negative(context);
    final pos = AppColors.positive(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Active sessions')),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Text(
              'Signed-in devices',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(8),
            Text(
              'Sign out to revoke active refresh tokens if a session looks unfamiliar.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.inkSecondary(context),
                height: 1.45,
              ),
            ),
            const Gap(24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.hairline(context)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.raised(context),
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    child: Icon(Icons.devices_outlined,
                        color: AppColors.accent(context), size: 20),
                  ),
                  const Gap(16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Current device session',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 15,
                                color: AppColors.inkPrimary(context),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: pos.withValues(alpha: 0.1),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.tag),
                              ),
                              child: Text(
                                'This device',
                                style: TextStyle(
                                  color: pos,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Gap(8),
                        Row(
                          children: [
                            Icon(Icons.verified_user_outlined,
                                size: 16,
                                color: AppColors.inkSecondary(context)),
                            const Gap(4),
                            Text(
                              'Active JWT and refresh token',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.inkSecondary(context),
                              ),
                            ),
                          ],
                        ),
                        const Gap(4),
                        Row(
                          children: [
                            Icon(Icons.access_time_rounded,
                                size: 16,
                                color: AppColors.inkSecondary(context)),
                            const Gap(4),
                            Text(
                              'Active now',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.inkSecondary(context),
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
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  HapticFeedback.heavyImpact();
                  await ref.read(authNotifierProvider.notifier).logout();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Signed out and revoked server tokens'),
                      ),
                    );
                  }
                },
                icon: Icon(Icons.exit_to_app_rounded, size: 18, color: neg),
                label: Text(
                  'Sign Out and Revoke Sessions',
                  style: TextStyle(color: neg),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: neg.withValues(alpha: 0.5)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
