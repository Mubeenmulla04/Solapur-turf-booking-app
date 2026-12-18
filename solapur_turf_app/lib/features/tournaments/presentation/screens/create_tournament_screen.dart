import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../owner/presentation/screens/owner_manage_turfs_screen.dart';
import '../providers/tournament_provider.dart';

class CreateTournamentScreen extends ConsumerStatefulWidget {
  const CreateTournamentScreen({super.key});

  @override
  ConsumerState<CreateTournamentScreen> createState() =>
      _CreateTournamentScreenState();
}

class _CreateTournamentScreenState
    extends ConsumerState<CreateTournamentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _entryFeeCtrl = TextEditingController();
  final _prizePoolCtrl = TextEditingController();
  final _maxTeamsCtrl = TextEditingController(text: '8');
  final _descCtrl = TextEditingController();

  String _sport = 'FOOTBALL';
  String _format = 'KNOCKOUT';
  String? _selectedTurfId;
  DateTime _startDate = DateTime.now().add(const Duration(days: 7));
  DateTime _endDate = DateTime.now().add(const Duration(days: 14));
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _entryFeeCtrl.dispose();
    _prizePoolCtrl.dispose();
    _maxTeamsCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    HapticFeedback.lightImpact();
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate.isBefore(_startDate)) {
            _endDate = _startDate.add(const Duration(days: 7));
          }
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('End date cannot be before start date'),
          backgroundColor: AppColors.negative(context),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);
    try {
      final apiFmt = DateFormat('yyyy-MM-dd');
      final entryFee = _entryFeeCtrl.text.trim().isEmpty
          ? 0.0
          : (double.tryParse(_entryFeeCtrl.text.trim()) ?? 0.0);
      final prizePool = _prizePoolCtrl.text.trim().isEmpty
          ? null
          : double.tryParse(_prizePoolCtrl.text.trim());

      final created =
          await ref.read(tournamentCreateProvider.notifier).createTournament(
                name: _nameCtrl.text.trim(),
                sportType: _sport,
                format: _format,
                entryFee: entryFee,
                maxTeams: int.parse(_maxTeamsCtrl.text.trim()),
                startDate: apiFmt.format(_startDate),
                endDate: apiFmt.format(_endDate),
                turfId: _selectedTurfId,
                description: _descCtrl.text.trim().isEmpty
                    ? null
                    : _descCtrl.text.trim(),
                prizePool: prizePool,
              );

      if (!mounted) return;
      if (created != null) {
        HapticFeedback.heavyImpact();
        ref.invalidate(tournamentsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Tournament launched'),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/owner/dashboard');
        }
      } else {
        HapticFeedback.vibrate();
        final msg = ref.read(tournamentCreateProvider).error?.toString() ??
            'Failed to launch tournament';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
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
    const formats = ['KNOCKOUT', 'LEAGUE', 'GROUP_AND_KNOCKOUT'];
    final dateFmt = DateFormat('dd MMM yyyy');
    final turfsAsync = ref.watch(myTurfsProvider);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(title: const Text('Create event')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tournament setup',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                        const Gap(4),
                        Text(
                          'Configure sport, schedule, entry fee, and prize pool.',
                          style: TextStyle(fontSize: 13, color: inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Event identity', Icons.style_outlined),
                  const Gap(12),
                  _buildCardGroup(context, [
                    AppTextField(
                      label: 'Tournament name',
                      hint: 'e.g. Solapur Super League',
                      controller: _nameCtrl,
                      validator: (v) =>
                          AppValidators.required(v, fieldName: 'Name'),
                      prefixIcon: const Icon(Icons.stadium_outlined, size: 18),
                      enabled: !_isLoading,
                      textCapitalization: TextCapitalization.words,
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Structure', Icons.account_tree_outlined),
                  const Gap(12),
                  _buildCardGroup(context, [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _sport,
                            decoration: const InputDecoration(
                              labelText: 'Sport',
                              isDense: true,
                            ),
                            items: sports
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(
                                      s.replaceAll('_', ' '),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _isLoading
                                ? null
                                : (v) => setState(() => _sport = v!),
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _format,
                            decoration: const InputDecoration(
                              labelText: 'Format',
                              isDense: true,
                            ),
                            items: formats
                                .map(
                                  (f) => DropdownMenuItem(
                                    value: f,
                                    child: Text(
                                      f.replaceAll('_', ' '),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _isLoading
                                ? null
                                : (v) => setState(() => _format = v!),
                          ),
                        ),
                      ],
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(context, 'Capacity and schedule',
                      Icons.date_range_outlined),
                  const Gap(12),
                  _buildCardGroup(context, [
                    AppTextField(
                      label: 'Maximum teams',
                      hint: 'e.g. 16',
                      controller: _maxTeamsCtrl,
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        if (n == null || n < 2 || n > 128) {
                          return 'Enter between 2 and 128 teams';
                        }
                        return null;
                      },
                      keyboardType: TextInputType.number,
                      prefixIcon: const Icon(Icons.groups_outlined, size: 18),
                      enabled: !_isLoading,
                    ),
                    if (turfsAsync.valueOrNull != null &&
                        turfsAsync.valueOrNull!.isNotEmpty) ...[
                      const Gap(16),
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedTurfId,
                        decoration: const InputDecoration(
                          labelText: 'Venue turf (optional)',
                          isDense: true,
                          prefixIcon: Icon(Icons.stadium_outlined, size: 18),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Any or multiple venues'),
                          ),
                          ...turfsAsync.valueOrNull!.map(
                            (turf) => DropdownMenuItem<String?>(
                              value: turf.turfId,
                              child: Text(turf.turfName,
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: _isLoading
                            ? null
                            : (v) => setState(() => _selectedTurfId = v),
                      ),
                    ],
                    const Gap(16),
                    Row(
                      children: [
                        Expanded(
                          child: _DateTile(
                            label: 'Start date',
                            date: dateFmt.format(_startDate),
                            onTap: () => _pickDate(true),
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: _DateTile(
                            label: 'End date',
                            date: dateFmt.format(_endDate),
                            onTap: () => _pickDate(false),
                          ),
                        ),
                      ],
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(context, 'Fees and prizes',
                      Icons.account_balance_wallet_outlined),
                  const Gap(12),
                  _buildCardGroup(context, [
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Entry fee (₹)',
                            hint: '0 for free',
                            controller: _entryFeeCtrl,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final n = double.tryParse(v.trim());
                              if (n == null || n < 0) {
                                return 'Enter 0 or positive amount';
                              }
                              return null;
                            },
                            keyboardType: TextInputType.number,
                            prefixIcon:
                                const Icon(Icons.payments_outlined, size: 18),
                            enabled: !_isLoading,
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: AppTextField(
                            label: 'Prize pool (₹)',
                            hint: 'e.g. 5000',
                            controller: _prizePoolCtrl,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return null;
                              final n = double.tryParse(v.trim());
                              if (n == null || n < 0) {
                                return 'Enter 0 or positive amount';
                              }
                              return null;
                            },
                            keyboardType: TextInputType.number,
                            prefixIcon:
                                const Icon(Icons.savings_outlined, size: 18),
                            enabled: !_isLoading,
                          ),
                        ),
                      ],
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(context, 'Rules and description',
                      Icons.info_outline_rounded),
                  const Gap(12),
                  _buildCardGroup(context, [
                    AppTextField(
                      label: 'Tournament rules',
                      hint: 'Optional rules or format notes',
                      controller: _descCtrl,
                      maxLines: 3,
                      enabled: !_isLoading,
                    ),
                  ]),
                  const Gap(32),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Launch Tournament'),
                    ),
                  ),
                  const Gap(32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
      BuildContext context, String title, IconData icon) {
    final sec = AppColors.inkSecondary(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: sec),
        const Gap(8),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: sec,
          ),
        ),
      ],
    );
  }

  Widget _buildCardGroup(BuildContext context, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  final String label;
  final String date;
  final VoidCallback onTap;

  const _DateTile({
    required this.label,
    required this.date,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.raised(context),
          border: Border.all(color: AppColors.hairline(context)),
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                Icon(Icons.edit_calendar_outlined,
                    size: 14, color: AppColors.accent(context)),
              ],
            ),
            const Gap(8),
            Text(
              date,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontFeatures: kTabularNums,
                color: AppColors.inkPrimary(context),
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
