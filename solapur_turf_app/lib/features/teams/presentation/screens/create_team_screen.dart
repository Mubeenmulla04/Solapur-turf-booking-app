import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/team_provider.dart';

class CreateTeamScreen extends ConsumerStatefulWidget {
  const CreateTeamScreen({super.key});

  @override
  ConsumerState<CreateTeamScreen> createState() => _CreateTeamScreenState();
}

class _CreateTeamScreenState extends ConsumerState<CreateTeamScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  String _sport = 'FOOTBALL';
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);

    try {
      final team = await ref.read(teamMutationProvider.notifier).createTeam(
            teamName: _nameCtrl.text.trim(),
            sportType: _sport,
            description: _descCtrl.text.trim(),
            homeCity: _cityCtrl.text.trim(),
          );
      if (team != null && mounted) {
        HapticFeedback.heavyImpact();
        ref.invalidate(myTeamsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Squad created'),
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
            'Failed to create team';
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
    const sports = [
      'FOOTBALL',
      'BOX_CRICKET',
      'BASKETBALL',
      'VOLLEYBALL',
      'TENNIS',
      'BADMINTON',
      'MULTI_SPORT',
    ];
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Create squad')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                      child: Icon(Icons.shield_outlined,
                          size: 28, color: accent),
                    ),
                  ),
                  const Gap(16),
                  Center(
                    child: Text(
                      'New team roster',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: inkPrimary,
                      ),
                    ),
                  ),
                  const Gap(8),
                  Center(
                    child: Text(
                      'Create a squad to invite teammates and enter tournaments.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: inkSecondary),
                    ),
                  ),
                  const Gap(28),
                  AppTextField(
                    label: 'Squad name',
                    hint: 'e.g. Solapur Strikers',
                    controller: _nameCtrl,
                    validator: (v) =>
                        AppValidators.required(v, fieldName: 'Squad name'),
                    prefixIcon: const Icon(Icons.group_outlined, size: 18),
                    enabled: !_isLoading,
                  ),
                  const Gap(16),
                  DropdownButtonFormField<String>(
                    initialValue: _sport,
                    decoration: const InputDecoration(
                      labelText: 'Primary sport',
                    ),
                    items: sports
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.replaceAll('_', ' ')),
                          ),
                        )
                        .toList(),
                    onChanged: _isLoading
                        ? null
                        : (v) => setState(() => _sport = v!),
                  ),
                  const Gap(16),
                  AppTextField(
                    label: 'Home locality',
                    hint: 'e.g. Hotgi Road, Solapur',
                    controller: _cityCtrl,
                    prefixIcon: const Icon(Icons.map_outlined, size: 18),
                    enabled: !_isLoading,
                  ),
                  const Gap(16),
                  AppTextField(
                    label: 'Description',
                    hint: 'Optional squad notes',
                    controller: _descCtrl,
                    maxLines: 3,
                    enabled: !_isLoading,
                  ),
                  const Gap(28),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Create Squad'),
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
