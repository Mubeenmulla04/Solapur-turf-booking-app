import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/team_provider.dart';

class JoinTeamScreen extends ConsumerStatefulWidget {
  const JoinTeamScreen({super.key});

  @override
  ConsumerState<JoinTeamScreen> createState() => _JoinTeamScreenState();
}

class _JoinTeamScreenState extends ConsumerState<JoinTeamScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    setState(() => _isLoading = true);
    try {
      final team = await ref
          .read(teamMutationProvider.notifier)
          .joinTeam(_codeCtrl.text.trim().toUpperCase());
      if (team != null && mounted) {
        HapticFeedback.heavyImpact();
        ref.invalidate(myTeamsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Joined squad'),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/user/teams');
        }
      } else if (mounted) {
        final errMsg = ref.read(teamMutationProvider).error?.toString() ??
            'Invalid team code';
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errMsg),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Join squad')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context),
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border:
                            Border.all(color: accent.withValues(alpha: 0.25)),
                      ),
                      child:
                          Icon(Icons.group_add_outlined, size: 28, color: accent),
                    ),
                  ),
                  const Gap(20),
                  Center(
                    child: Text(
                      'Join with invite code',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                        color: inkPrimary,
                      ),
                    ),
                  ),
                  const Gap(8),
                  Center(
                    child: Text(
                      'Enter the 8-character squad code shared by your captain.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: inkSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const Gap(32),
                  AppTextField(
                    label: 'Squad code',
                    hint: 'ABCD1234',
                    controller: _codeCtrl,
                    validator: AppValidators.teamCode,
                    prefixIcon: const Icon(Icons.key_outlined, size: 18),
                    enabled: !_isLoading,
                    textCapitalization: TextCapitalization.characters,
                  ),
                  const Gap(24),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Join Squad'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
