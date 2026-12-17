import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import 'owner_manage_turfs_screen.dart';

class OwnerSlotsScreen extends ConsumerStatefulWidget {
  final String? initialTurfId;
  const OwnerSlotsScreen({super.key, this.initialTurfId});

  @override
  ConsumerState<OwnerSlotsScreen> createState() => _OwnerSlotsScreenState();
}

class _OwnerSlotsScreenState extends ConsumerState<OwnerSlotsScreen> {
  String? _selectedTurfId;
  DateTime _selectedDate = DateTime.now();
  bool _loadingSlots = false;
  String? _togglingKey;
  List<Map<String, dynamic>> _slots = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedTurfId = widget.initialTurfId;
    if (_selectedTurfId != null) {
      Future.microtask(_loadSlots);
    }
  }

  Future<void> _loadSlots() async {
    if (_selectedTurfId == null) return;
    setState(() {
      _loadingSlots = true;
      _error = null;
    });
    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final res = await ref.read(apiClientProvider).get(
        '/owner/slots/all',
        queryParameters: {'turfId': _selectedTurfId, 'date': dateStr},
      );
      final data = res.data is Map ? res.data['data'] : res.data;
      final list = (data as List? ?? []).cast<Map<String, dynamic>>();
      if (mounted) {
        setState(() {
          _slots = list;
          _loadingSlots = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loadingSlots = false;
        });
      }
    }
  }

  Future<void> _toggleSlot(Map<String, dynamic> slot) async {
    if (_selectedTurfId == null) return;
    final status = (slot['status'] ?? 'AVAILABLE').toString().toUpperCase();
    if (status == 'BOOKED') return;

    final startTime = slot['startTime'].toString();
    final endTime = slot['endTime'].toString();
    final key = '$startTime-$endTime';
    setState(() => _togglingKey = key);
    try {
      await ref.read(apiClientProvider).post('/owner/slots/toggle-block', data: {
        'turfId': _selectedTurfId,
        'date': DateFormat('yyyy-MM-dd').format(_selectedDate),
        'startTime': startTime,
        'endTime': endTime,
      });
      await _loadSlots();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(status == 'BLOCKED' ? 'Slot reopened for booking' : 'Slot blocked for maintenance'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update slot: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _togglingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final turfsAsync = ref.watch(myTurfsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundLight,
        elevation: 0,
        title: const Text(
          'Slot Calendar & Blocking',
          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
      ),
      body: turfsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (e, _) => AppErrorWidget(
          message: e.toString(),
          onRetry: () => ref.invalidate(myTurfsProvider),
        ),
        data: (turfs) {
          if (turfs.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.stadium_outlined,
              title: 'No Turfs Listed',
              subtitle: 'Add a turf listing first to manage slot availability and maintenance blocks.',
            );
          }

          if (_selectedTurfId == null) {
            _selectedTurfId = turfs.first.turfId;
            Future.microtask(_loadSlots);
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: turfs.any((t) => t.turfId == _selectedTurfId)
                          ? _selectedTurfId
                          : turfs.first.turfId,
                      decoration: InputDecoration(
                        labelText: 'Select Turf',
                        filled: true,
                        fillColor: AppColors.surfaceLight,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: turfs
                          .map((TurfListing t) => DropdownMenuItem(
                                value: t.turfId,
                                child: Text(t.turfName, overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedTurfId = val);
                          _loadSlots();
                        }
                      },
                    ),
                    const Gap(12),
                    SizedBox(
                      height: 68,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: 14,
                        separatorBuilder: (_, __) => const Gap(8),
                        itemBuilder: (_, idx) {
                          final d = DateTime.now().add(Duration(days: idx));
                          final selected = d.year == _selectedDate.year &&
                              d.month == _selectedDate.month &&
                              d.day == _selectedDate.day;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              setState(() => _selectedDate = d);
                              _loadSlots();
                            },
                            child: Container(
                              width: 58,
                              decoration: BoxDecoration(
                                color: selected ? AppColors.primary : AppColors.surfaceLight,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected ? AppColors.primary : AppColors.dividerLight,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    DateFormat('EEE').format(d),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: selected ? Colors.white70 : AppColors.textSecondaryLight,
                                    ),
                                  ),
                                  const Gap(2),
                                  Text(
                                    DateFormat('d').format(d),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: selected ? Colors.white : AppColors.textPrimaryLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _loadingSlots
                    ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                    : _error != null
                        ? AppErrorWidget(message: _error!, onRetry: _loadSlots)
                        : _slots.isEmpty
                            ? const EmptyStateWidget(
                                icon: Icons.schedule_rounded,
                                title: 'No Slots Found',
                                subtitle: 'Adjust operating hours or select another date.',
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.all(20),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 2.0,
                                ),
                                itemCount: _slots.length,
                                itemBuilder: (_, i) {
                                  final slot = _slots[i];
                                  final status = (slot['status'] ?? 'AVAILABLE').toString().toUpperCase();
                                  final isBooked = status == 'BOOKED';
                                  final isBlocked = status == 'BLOCKED' || status == 'MAINTENANCE';
                                  final key = '${slot['startTime']}-${slot['endTime']}';
                                  final busy = _togglingKey == key;

                                  final bg = isBooked
                                      ? AppColors.surfaceVariantLight
                                      : isBlocked
                                          ? AppColors.error.withValues(alpha: 0.1)
                                          : AppColors.primaryContainer.withValues(alpha: 0.45);
                                  final border = isBooked
                                      ? AppColors.dividerLight
                                      : isBlocked
                                          ? AppColors.error
                                          : AppColors.primary;

                                  return InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: (isBooked || busy) ? null : () => _toggleSlot(slot),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  '${AppFormatters.formatTimeString(slot['startTime'].toString())} - ${AppFormatters.formatTimeString(slot['endTime'].toString())}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const Gap(4),
                                                Text(
                                                  isBooked
                                                      ? 'Booked'
                                                      : isBlocked
                                                          ? 'Blocked (Tap to open)'
                                                          : 'Open (Tap to block)',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: isBlocked
                                                        ? AppColors.error
                                                        : isBooked
                                                            ? AppColors.textSecondaryLight
                                                            : AppColors.primaryDark,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (busy)
                                            const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          );
        },
      ),
    ),
    );
  }
}
