import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';

class ThemeSettingsScreen extends ConsumerWidget {
  const ThemeSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final themeNotifier = ref.read(themeProvider.notifier);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: Text(
            'Display & theme',
            style: TextStyle(
              color: AppColors.inkPrimary(context),
              fontWeight: FontWeight.w500,
              fontSize: 18,
            ),
          ),
          backgroundColor: AppColors.canvas(context),
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: AppColors.inkPrimary(context)),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: AppColors.hairline(context)),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Choose your appearance',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(6),
            Text(
              'Customize how Solapur Turf looks on your device.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.inkSecondary(context),
                height: 1.4,
              ),
            ),
            const Gap(24),
            _buildThemeCard(
              context,
              title: 'Light mode',
              description: 'High-contrast mineral chalk surface for daytime.',
              icon: Icons.light_mode_outlined,
              isSelected: themeMode == ThemeMode.light,
              onTap: () {
                HapticFeedback.selectionClick();
                themeNotifier.setTheme(ThemeMode.light);
              },
            ),
            const Gap(12),
            _buildThemeCard(
              context,
              title: 'Dark mode',
              description: 'Floodlit graphite palette for evening matches.',
              icon: Icons.dark_mode_outlined,
              isSelected: themeMode == ThemeMode.dark,
              onTap: () {
                HapticFeedback.selectionClick();
                themeNotifier.setTheme(ThemeMode.dark);
              },
            ),
            const Gap(12),
            _buildThemeCard(
              context,
              title: 'System default',
              description: 'Matches your device appearance setting.',
              icon: Icons.brightness_auto_outlined,
              isSelected: themeMode == ThemeMode.system,
              onTap: () {
                HapticFeedback.selectionClick();
                themeNotifier.setTheme(ThemeMode.system);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final accent = AppColors.accent(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.raised(context)
              : AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: isSelected ? accent : AppColors.hairline(context),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.accentSoft(context)
                    : AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(
                icon,
                color: isSelected ? accent : AppColors.inkSecondary(context),
                size: 22,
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
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                  const Gap(4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.3,
                      color: AppColors.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const Gap(12),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected ? accent : AppColors.inkMuted(context),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
