import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../providers/profile_provider.dart';

class UserEditProfileScreen extends ConsumerStatefulWidget {
  const UserEditProfileScreen({super.key});

  @override
  ConsumerState<UserEditProfileScreen> createState() =>
      _UserEditProfileScreenState();
}

class _UserEditProfileScreenState extends ConsumerState<UserEditProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _profileSaving = false;
  bool _profileLoaded = false;

  final _curPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  final _confirmPwCtrl = TextEditingController();
  bool _curPwVisible = false;
  bool _newPwVisible = false;
  bool _confirmPwVisible = false;
  bool _pwSaving = false;
  final _pwFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _prefillProfile(ref.read(userProfileProvider).valueOrNull);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _curPwCtrl.dispose();
    _newPwCtrl.dispose();
    _confirmPwCtrl.dispose();
    super.dispose();
  }

  void _prefillProfile(dynamic user) {
    if (!_profileLoaded && user != null) {
      _nameCtrl.text = user.fullName;
      _phoneCtrl.text = user.phone ?? '';
      _profileLoaded = true;
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      _showSnack('Full name must be at least 2 characters', isError: true);
      return;
    }
    final phone = _phoneCtrl.text.trim();
    if (phone.isNotEmpty) {
      final phoneErr = AppValidators.phone(phone);
      if (phoneErr != null) {
        _showSnack(phoneErr, isError: true);
        return;
      }
    }
    setState(() => _profileSaving = true);
    try {
      final payload = <String, dynamic>{'fullName': name};
      if (phone.isNotEmpty) {
        payload['phone'] = phone;
      }
      await ref.read(updateProfileProvider(payload).future);
      if (mounted) {
        HapticFeedback.mediumImpact();
        _showSnack('Profile updated');
      }
    } catch (e) {
      if (mounted) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    } finally {
      if (mounted) setState(() => _profileSaving = false);
    }
  }

  Future<void> _changePassword() async {
    if (!_pwFormKey.currentState!.validate()) return;
    setState(() => _pwSaving = true);
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post('/users/me/change-password', data: {
        'currentPassword': _curPwCtrl.text,
        'newPassword': _newPwCtrl.text,
        'confirmPassword': _confirmPwCtrl.text,
      });
      if (mounted) {
        HapticFeedback.heavyImpact();
        _curPwCtrl.clear();
        _newPwCtrl.clear();
        _confirmPwCtrl.clear();
        _showSnack('Password updated');
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Incorrect current password or server error', isError: true);
      }
    } finally {
      if (mounted) setState(() => _pwSaving = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
            const Gap(8),
            Expanded(child: Text(msg)),
          ],
        ),
        backgroundColor:
            isError ? AppColors.negative(context) : AppColors.positive(context),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userProfileProvider, (_, next) {
      next.whenData((user) {
        if (mounted && !_profileLoaded) {
          setState(() => _prefillProfile(user));
        }
      });
    });

    final accent = AppColors.accent(context);
    final inkMuted = AppColors.inkMuted(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: const Text('Account'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: accent,
          unselectedLabelColor: inkMuted,
          indicatorColor: accent,
          indicatorWeight: 2,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          tabs: const [
            Tab(text: 'Edit profile'),
            Tab(text: 'Change password'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _EditProfileTab(
            nameCtrl: _nameCtrl,
            phoneCtrl: _phoneCtrl,
            isSaving: _profileSaving,
            onSave: _saveProfile,
          ),
          _ChangePasswordTab(
            formKey: _pwFormKey,
            curPwCtrl: _curPwCtrl,
            newPwCtrl: _newPwCtrl,
            confirmPwCtrl: _confirmPwCtrl,
            curVisible: _curPwVisible,
            newVisible: _newPwVisible,
            confirmVisible: _confirmPwVisible,
            onToggleCur: () => setState(() => _curPwVisible = !_curPwVisible),
            onToggleNew: () => setState(() => _newPwVisible = !_newPwVisible),
            onToggleConfirm: () =>
                setState(() => _confirmPwVisible = !_confirmPwVisible),
            isSaving: _pwSaving,
            onSave: _changePassword,
          ),
        ],
      ),
    );
  }
}

class _EditProfileTab extends StatelessWidget {
  final TextEditingController nameCtrl;
  final TextEditingController phoneCtrl;
  final bool isSaving;
  final VoidCallback onSave;

  const _EditProfileTab({
    required this.nameCtrl,
    required this.phoneCtrl,
    required this.isSaving,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: AppColors.accentSoft(context),
              child: Text(
                nameCtrl.text.isNotEmpty
                    ? nameCtrl.text[0].toUpperCase()
                    : '?',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w500,
                  color: accent,
                ),
              ),
            ),
          ),
          const Gap(28),
          const _FieldLabel('Full name'),
          const Gap(8),
          TextField(
            controller: nameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Your full name',
              prefixIcon: Icon(Icons.person_outline_rounded,
                  color: AppColors.inkSecondary(context), size: 18),
            ),
          ),
          const Gap(20),
          const _FieldLabel('Phone number'),
          const Gap(8),
          TextField(
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              hintText: '+91 9876543210',
              prefixIcon: Icon(Icons.phone_outlined,
                  color: AppColors.inkSecondary(context), size: 18),
            ),
          ),
          const Gap(32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isSaving ? null : onSave,
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Save Changes'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordTab extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController curPwCtrl;
  final TextEditingController newPwCtrl;
  final TextEditingController confirmPwCtrl;
  final bool curVisible;
  final bool newVisible;
  final bool confirmVisible;
  final VoidCallback onToggleCur;
  final VoidCallback onToggleNew;
  final VoidCallback onToggleConfirm;
  final bool isSaving;
  final VoidCallback onSave;

  const _ChangePasswordTab({
    required this.formKey,
    required this.curPwCtrl,
    required this.newPwCtrl,
    required this.confirmPwCtrl,
    required this.curVisible,
    required this.newVisible,
    required this.confirmVisible,
    required this.onToggleCur,
    required this.onToggleNew,
    required this.onToggleConfirm,
    required this.isSaving,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Icon(Icons.lock_outline_rounded, color: accent, size: 24),
              ),
            ),
            const Gap(12),
            Center(
              child: Text(
                'Update your account password',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.inkSecondary(context),
                ),
              ),
            ),
            const Gap(28),
            const _FieldLabel('Current password'),
            const Gap(8),
            TextFormField(
              controller: curPwCtrl,
              obscureText: !curVisible,
              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              decoration: _pwDeco(
                context: context,
                hint: 'Current password',
                visible: curVisible,
                onToggle: onToggleCur,
              ),
            ),
            const Gap(20),
            const _FieldLabel('New password'),
            const Gap(8),
            TextFormField(
              controller: newPwCtrl,
              obscureText: !newVisible,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (v.length < 8) return 'Minimum 8 characters';
                return null;
              },
              decoration: _pwDeco(
                context: context,
                hint: 'At least 8 characters',
                visible: newVisible,
                onToggle: onToggleNew,
              ),
            ),
            const Gap(20),
            const _FieldLabel('Confirm new password'),
            const Gap(8),
            TextFormField(
              controller: confirmPwCtrl,
              obscureText: !confirmVisible,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Required';
                if (v != newPwCtrl.text) return 'Passwords do not match';
                return null;
              },
              decoration: _pwDeco(
                context: context,
                hint: 'Repeat new password',
                visible: confirmVisible,
                onToggle: onToggleConfirm,
              ),
            ),
            const Gap(16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: hairline),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: accent, size: 18),
                  const Gap(8),
                  Expanded(
                    child: Text(
                      'Use a mix of letters, numbers, and symbols instead of your name or email.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSecondary(context),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Gap(28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isSaving ? null : onSave,
                child: isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Update Password'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _pwDeco({
    required BuildContext context,
    required String hint,
    required bool visible,
    required VoidCallback onToggle,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(Icons.lock_outline_rounded,
          color: AppColors.inkSecondary(context), size: 18),
      suffixIcon: IconButton(
        icon: Icon(
          visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: AppColors.inkMuted(context),
          size: 18,
        ),
        onPressed: onToggle,
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.inkSecondary(context),
      ),
    );
  }
}
