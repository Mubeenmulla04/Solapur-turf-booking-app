import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/admin_providers.dart';

class AdminPlatformSettingsScreen extends ConsumerStatefulWidget {
  const AdminPlatformSettingsScreen({super.key});

  @override
  ConsumerState<AdminPlatformSettingsScreen> createState() =>
      _AdminPlatformSettingsScreenState();
}

class _AdminPlatformSettingsScreenState
    extends ConsumerState<AdminPlatformSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _commissionCtrl = TextEditingController();
  final _maxBookingsCtrl = TextEditingController();
  final _platformNameCtrl = TextEditingController();
  final _supportEmailCtrl = TextEditingController();
  bool _maintenanceMode = false;
  bool _saving = false;
  bool _loaded = false;

  @override
  void dispose() {
    _commissionCtrl.dispose();
    _maxBookingsCtrl.dispose();
    _platformNameCtrl.dispose();
    _supportEmailCtrl.dispose();
    super.dispose();
  }

  void _populateFromData(Map<String, dynamic> data) {
    if (_loaded) return;
    _loaded = true;
    _commissionCtrl.text = (data['commissionPercent'] ?? 3).toString();
    _maxBookingsCtrl.text = (data['maxBookingsPerUser'] ?? 5).toString();
    _platformNameCtrl.text =
        (data['platformName'] ?? 'Solapur Turf').toString();
    _supportEmailCtrl.text = (data['supportEmail'] ?? '').toString();
    _maintenanceMode = data['maintenanceMode'] as bool? ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(adminSettingsProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: Text(
          'Platform Settings',
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 18,
            color: AppColors.inkPrimary(context),
          ),
        ),
        backgroundColor: AppColors.canvas(context),
        foregroundColor: AppColors.inkPrimary(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline(context)),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _saveSettings,
            child: Text(
              'Save',
              style: TextStyle(
                color: AppColors.accent(context),
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
      body: settingsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: AppColors.accent(context)),
        ),
        error: (_, __) => AppErrorWidget(
          message: 'Failed to load platform settings.',
          onRetry: () => ref.invalidate(adminSettingsProvider),
        ),
        data: (data) {
          _populateFromData(data);
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const _SectionHeader(
                  icon: Icons.currency_rupee_rounded,
                  label: 'Financial',
                ),
                const Gap(12),
                _SettingField(
                  controller: _commissionCtrl,
                  label: 'Platform commission (%)',
                  hint: 'e.g. 3',
                  icon: Icons.percent_rounded,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    if (n == null || n < 0 || n > 50) {
                      return 'Enter a value between 0 and 50';
                    }
                    return null;
                  },
                ),
                const Gap(24),
                const _SectionHeader(
                  icon: Icons.confirmation_number_outlined,
                  label: 'Booking limits',
                ),
                const Gap(12),
                _SettingField(
                  controller: _maxBookingsCtrl,
                  label: 'Max bookings per user',
                  hint: 'e.g. 5',
                  icon: Icons.bookmark_border_rounded,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n < 1) return 'Enter a positive number';
                    return null;
                  },
                ),
                const Gap(24),
                const _SectionHeader(
                  icon: Icons.info_outline_rounded,
                  label: 'Platform info',
                ),
                const Gap(12),
                _SettingField(
                  controller: _platformNameCtrl,
                  label: 'Platform name',
                  hint: 'Solapur Turf',
                  icon: Icons.sports_soccer_rounded,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const Gap(12),
                _SettingField(
                  controller: _supportEmailCtrl,
                  label: 'Support email',
                  hint: 'support@solapurturf.com',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
                const Gap(24),
                const _SectionHeader(
                  icon: Icons.build_outlined,
                  label: 'System status',
                ),
                const Gap(12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(
                      color: _maintenanceMode
                          ? AppColors.negative(context)
                          : AppColors.hairline(context),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.raised(context),
                          borderRadius:
                              BorderRadius.circular(AppRadii.control),
                        ),
                        child: Icon(
                          Icons.construction_rounded,
                          color: _maintenanceMode
                              ? AppColors.negative(context)
                              : AppColors.inkSecondary(context),
                          size: 20,
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Maintenance mode',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                                color: AppColors.inkPrimary(context),
                              ),
                            ),
                            const Gap(2),
                            Text(
                              _maintenanceMode
                                  ? 'Platform is currently in maintenance mode'
                                  : 'Platform is operational',
                              style: TextStyle(
                                fontSize: 12,
                                color: _maintenanceMode
                                    ? AppColors.negative(context)
                                    : AppColors.inkSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _maintenanceMode,
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          setState(() => _maintenanceMode = v);
                        },
                        activeTrackColor: AppColors.negative(context),
                      ),
                    ],
                  ),
                ),
                const Gap(28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _saveSettings,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: Text(
                      _saving ? 'Saving settings' : 'Save settings',
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent(context),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);

    try {
      final dio = ref.read(apiClientProvider);
      final parsedCommission = double.tryParse(_commissionCtrl.text.trim()) ?? 3.0;
      await dio.put('/admin/settings', data: {
        'commissionPercent': parsedCommission,
        'maxBookingsPerUser': int.tryParse(_maxBookingsCtrl.text) ?? 5,
        'platformName': _platformNameCtrl.text.trim(),
        'supportEmail': _supportEmailCtrl.text.trim(),
        'maintenanceMode': _maintenanceMode,
      });
      await dio.put('/admin/commission-settings', data: {
        'commissionPercentage': parsedCommission,
        'notes': 'Updated from Platform Settings',
      });

      ref.invalidate(adminSettingsProvider);
      setState(() {
        _saving = false;
        _loaded = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_outline_rounded,
                    color: Colors.white, size: 18),
                Gap(8),
                Text('Settings saved'),
              ],
            ),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (_) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to save settings'),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;
  const _SectionHeader({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.inkSecondary(context), size: 18),
        const Gap(8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.inkSecondary(context),
          ),
        ),
      ],
    );
  }
}

class _SettingField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;

  const _SettingField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      style: TextStyle(
        fontSize: 14,
        color: AppColors.inkPrimary(context),
        fontFeatures: kTabularNums,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(
          icon,
          color: AppColors.inkSecondary(context),
          size: 18,
        ),
        filled: true,
        fillColor: AppColors.cardSurface(context),
      ),
    );
  }
}
