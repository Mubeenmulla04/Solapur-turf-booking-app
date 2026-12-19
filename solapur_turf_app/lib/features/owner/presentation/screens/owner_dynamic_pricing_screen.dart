import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/dynamic_pricing_rule.dart';
import '../providers/pricing_provider.dart';
import 'owner_manage_turfs_screen.dart';

class OwnerDynamicPricingScreen extends ConsumerStatefulWidget {
  final String turfId;
  const OwnerDynamicPricingScreen({super.key, required this.turfId});

  @override
  ConsumerState<OwnerDynamicPricingScreen> createState() =>
      _OwnerDynamicPricingScreenState();
}

class _OwnerDynamicPricingScreenState
    extends ConsumerState<OwnerDynamicPricingScreen> {
  late String _selectedTurfId;

  @override
  void initState() {
    super.initState();
    _selectedTurfId = widget.turfId;
  }

  @override
  Widget build(BuildContext context) {
    final turfsAsync = ref.watch(myTurfsProvider);
    final turfs = turfsAsync.valueOrNull ?? const [];
    final activeTurfId = turfs.any((t) => t.turfId == _selectedTurfId)
        ? _selectedTurfId
        : (turfs.isNotEmpty ? turfs.first.turfId : _selectedTurfId);

    final rulesAsync = ref.watch(pricingRulesProvider(activeTurfId));
    final notifier = ref.read(pricingRulesProvider(activeTurfId).notifier);
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: const Text('Dynamic pricing'),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              onPressed: () => _showAddRuleSheet(context, notifier),
            ),
          ],
        ),
        body: Column(
          children: [
            if (turfs.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: cardSurface,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: hairline),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: activeTurfId,
                      isExpanded: true,
                      items: turfs
                          .map((t) => DropdownMenuItem<String>(
                                value: t.turfId,
                                child: Text(
                                  t.turfName,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.inkPrimary(context),
                                  ),
                                ),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedTurfId = val);
                        }
                      },
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: hairline),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: accent, size: 18),
                    const Gap(8),
                    Expanded(
                      child: Text(
                        'Multipliers scale the base hourly rate (e.g., 1.2x adds 20%) when a booking overlaps the time window.',
                        style: TextStyle(
                          color: AppColors.inkSecondary(context),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: rulesAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: accent),
                ),
                error: (e, __) => Center(child: Text('Error: $e')),
                data: (rules) => rules.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_calendar_outlined,
                                size: 40, color: AppColors.inkMuted(context)),
                            const Gap(12),
                            Text(
                              'No pricing rules set',
                              style: TextStyle(
                                  color: AppColors.inkSecondary(context)),
                            ),
                            const Gap(16),
                            ElevatedButton.icon(
                              onPressed: () =>
                                  _showAddRuleSheet(context, notifier),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add Rule'),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(160, 44),
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        color: accent,
                        onRefresh: () async => ref
                            .invalidate(pricingRulesProvider(activeTurfId)),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                          itemCount: rules.length,
                          separatorBuilder: (_, __) => const Gap(12),
                          itemBuilder: (_, i) => _RuleCard(
                            rule: rules[i],
                            onDelete: () => notifier.deleteRule(rules[i].id!),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: accent,
          foregroundColor:
              AppColors.isDark(context) ? AppColors.backgroundDark : Colors.white,
          elevation: 0,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Refresh'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          onPressed: () {
            ref.invalidate(pricingRulesProvider(activeTurfId));
            HapticFeedback.mediumImpact();
          },
        ),
      ),
    );
  }

  void _showAddRuleSheet(BuildContext context, PricingRules notifier) {
    final startCtrl = TextEditingController(text: '17:00');
    final endCtrl = TextEditingController(text: '22:00');
    final multiplierCtrl = TextEditingController(text: '1.2');
    final descCtrl = TextEditingController();
    int? selectedDay;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 24,
            left: 24,
            right: 24,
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
                'Add pricing rule',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(ctx),
                ),
              ),
              const Gap(16),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'e.g. Evening Peak',
                  prefixIcon: Icon(Icons.description_outlined, size: 18),
                ),
              ),
              const Gap(12),
              Row(
                children: [
                  Expanded(
                    child: _sheetField(
                      startCtrl,
                      'Start time',
                      '17:00',
                      Icons.schedule_rounded,
                    ),
                  ),
                  const Gap(12),
                  Expanded(
                    child: _sheetField(
                      endCtrl,
                      'End time',
                      '22:00',
                      Icons.timer_off_outlined,
                    ),
                  ),
                ],
              ),
              const Gap(12),
              _sheetField(
                multiplierCtrl,
                'Rate multiplier',
                '1.2',
                Icons.trending_up_rounded,
                inputType: TextInputType.number,
              ),
              const Gap(12),
              DropdownButtonFormField<int>(
                decoration: const InputDecoration(
                  labelText: 'Day of week (optional)',
                  prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                ),
                initialValue: selectedDay,
                items: const [
                  DropdownMenuItem(value: null, child: Text('All Days')),
                  DropdownMenuItem(value: 1, child: Text('Monday')),
                  DropdownMenuItem(value: 2, child: Text('Tuesday')),
                  DropdownMenuItem(value: 3, child: Text('Wednesday')),
                  DropdownMenuItem(value: 4, child: Text('Thursday')),
                  DropdownMenuItem(value: 5, child: Text('Friday')),
                  DropdownMenuItem(value: 6, child: Text('Saturday')),
                  DropdownMenuItem(value: 7, child: Text('Sunday')),
                ],
                onChanged: (v) => setSheet(() => selectedDay = v),
              ),
              const Gap(20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    try {
                      final m =
                          double.tryParse(multiplierCtrl.text.trim()) ?? 1.0;
                      await notifier.addRule(
                        DynamicPricingRule(
                          startTime: '${startCtrl.text.trim()}:00',
                          endTime: '${endCtrl.text.trim()}:00',
                          multiplier: m,
                          dayOfWeek: selectedDay,
                          description: descCtrl.text.trim(),
                        ),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  },
                  child: const Text('Save Rule'),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      startCtrl.dispose();
      endCtrl.dispose();
      multiplierCtrl.dispose();
      descCtrl.dispose();
    });
  }

  Widget _sheetField(
    TextEditingController ctrl,
    String label,
    String hint,
    IconData icon, {
    TextInputType inputType = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: inputType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 18),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  final DynamicPricingRule rule;
  final VoidCallback onDelete;

  const _RuleCard({required this.rule, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    var dayLabel = 'Daily';
    if (rule.dayOfWeek != null) {
      const days = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      dayLabel = days[rule.dayOfWeek!];
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: const Icon(Icons.trending_up_rounded,
                color: AppColors.warning, size: 20),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rule.description ?? 'Pricing Rule',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                const Gap(4),
                Text(
                  '${rule.startTime.substring(0, 5)} - ${rule.endTime.substring(0, 5)} · $dayLabel',
                  style: TextStyle(
                    fontSize: 13,
                    fontFeatures: kTabularNums,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${rule.multiplier}x',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  fontFeatures: kTabularNums,
                  color: AppColors.warning,
                ),
              ),
              IconButton(
                icon: Icon(Icons.delete_outline_rounded,
                    color: AppColors.negative(context), size: 18),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
