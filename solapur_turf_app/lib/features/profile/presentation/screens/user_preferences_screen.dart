import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/profile_provider.dart';

class UserPreferencesScreen extends ConsumerStatefulWidget {
  const UserPreferencesScreen({super.key});

  @override
  ConsumerState<UserPreferencesScreen> createState() =>
      _UserPreferencesScreenState();
}

class _UserPreferencesScreenState extends ConsumerState<UserPreferencesScreen> {
  final List<String> _sportsOptions = [
    'Football',
    'Box Cricket',
    'Tennis',
    'Basketball',
    'Badminton',
    'Volleyball',
  ];

  final List<String> _timeSlotOptions = [
    'Early Morning (5 AM - 8 AM)',
    'Morning (8 AM - 12 PM)',
    'Afternoon (12 PM - 4 PM)',
    'Evening (4 PM - 8 PM)',
    'Late Night (8 PM - 12 AM)',
  ];

  late Set<String> _selectedSports;
  late Set<String> _selectedTimeSlots;
  bool _isSaving = false;
  bool _initializedFromProfile = false;

  void _applyProfile(dynamic profile) {
    if (_initializedFromProfile || profile == null) return;
    _initializedFromProfile = true;
    final sportsRaw = profile.favoriteSports as String?;
    if (sportsRaw != null && sportsRaw.trim().isNotEmpty) {
      _selectedSports.addAll(
        sportsRaw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty),
      );
    }
    final slotsRaw = profile.preferredTimeSlots as String?;
    if (slotsRaw != null && slotsRaw.trim().isNotEmpty) {
      _selectedTimeSlots.addAll(
        slotsRaw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedSports = {};
    _selectedTimeSlots = {};
    _applyProfile(ref.read(userProfileProvider).valueOrNull);
  }

  Future<void> _savePreferences() async {
    setState(() => _isSaving = true);
    try {
      final updates = {
        'favoriteSports': _selectedSports.join(', '),
        'preferredTimeSlots': _selectedTimeSlots.join(', '),
      };
      await ref.read(updateProfileProvider(updates).future);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Preferences saved')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userProfileProvider, (_, next) {
      next.whenData((profile) {
        if (mounted && !_initializedFromProfile) {
          setState(() => _applyProfile(profile));
        }
      });
    });

    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Preferences')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Playing preferences',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                  color: inkPrimary,
                ),
              ),
              const Gap(8),
              Text(
                'Used to prioritize relevant sports and time slots.',
                style: TextStyle(fontSize: 14, color: inkSecondary, height: 1.4),
              ),
              const Gap(28),
              Text(
                'Favorite sports',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: inkPrimary,
                ),
              ),
              const Gap(12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _sportsOptions.map((sport) {
                  final isSelected = _selectedSports.contains(sport);
                  return FilterChip(
                    label: Text(sport),
                    selected: isSelected,
                    onSelected: (selected) {
                      HapticFeedback.lightImpact();
                      setState(() {
                        selected
                            ? _selectedSports.add(sport)
                            : _selectedSports.remove(sport);
                      });
                    },
                    backgroundColor: AppColors.cardSurface(context),
                    selectedColor: AppColors.accentSoft(context),
                    checkmarkColor: accent,
                    labelStyle: TextStyle(
                      color: isSelected ? accent : inkSecondary,
                      fontWeight:
                          isSelected ? FontWeight.w500 : FontWeight.w400,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: BorderSide(color: isSelected ? accent : hairline),
                    ),
                  );
                }).toList(),
              ),
              const Gap(28),
              Text(
                'Preferred time slots',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: inkPrimary,
                ),
              ),
              const Gap(12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _timeSlotOptions.map((slot) {
                  final isSelected = _selectedTimeSlots.contains(slot);
                  return FilterChip(
                    label: Text(slot.split(' (')[0]),
                    tooltip: slot,
                    selected: isSelected,
                    onSelected: (selected) {
                      HapticFeedback.lightImpact();
                      setState(() {
                        selected
                            ? _selectedTimeSlots.add(slot)
                            : _selectedTimeSlots.remove(slot);
                      });
                    },
                    backgroundColor: AppColors.cardSurface(context),
                    selectedColor: AppColors.accentSoft(context),
                    checkmarkColor: accent,
                    labelStyle: TextStyle(
                      color: isSelected ? accent : inkSecondary,
                      fontWeight:
                          isSelected ? FontWeight.w500 : FontWeight.w400,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: BorderSide(color: isSelected ? accent : hairline),
                    ),
                  );
                }).toList(),
              ),
              const Gap(40),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _savePreferences,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Save Preferences'),
                ),
              ),
              const Gap(32),
            ],
          ),
        ),
      ),
    );
  }
}
