import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/turf/presentation/providers/turf_provider.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

class SolapurArea {
  final String name;
  final String label;
  final String subtitle;
  final double? latitude;
  final double? longitude;
  final bool isAllSolapur;

  const SolapurArea({
    required this.name,
    required this.label,
    required this.subtitle,
    this.latitude,
    this.longitude,
    this.isAllSolapur = false,
  });
}

const List<SolapurArea> kSolapurAreas = [
  SolapurArea(
    name: 'All Solapur',
    label: AppConstants.defaultLocationLabel,
    subtitle: 'Browse all verified turfs across Solapur',
    isAllSolapur: true,
  ),
  SolapurArea(
    name: 'Hotgi Road',
    label: 'Hotgi Road, Solapur',
    subtitle: 'Siddheshwar Temple & Old Airport Road',
    latitude: 17.6599,
    longitude: 75.9064,
  ),
  SolapurArea(
    name: 'Saat Rasta',
    label: 'Saat Rasta, Solapur',
    subtitle: 'Central Solapur & Civil Lines',
    latitude: 17.6697,
    longitude: 75.9016,
  ),
  SolapurArea(
    name: 'Jule Solapur',
    label: 'Jule Solapur, Solapur',
    subtitle: 'Vijapur Road Extension & South Solapur',
    latitude: 17.6433,
    longitude: 75.9029,
  ),
  SolapurArea(
    name: 'Vijapur Road',
    label: 'Vijapur Road, Solapur',
    subtitle: 'Solapur University & Railway Crossing',
    latitude: 17.6552,
    longitude: 75.8878,
  ),
  SolapurArea(
    name: 'Akkalkot Road',
    label: 'Akkalkot Road, Solapur',
    subtitle: 'MIDC & Eastern Solapur',
    latitude: 17.6656,
    longitude: 75.9328,
  ),
  SolapurArea(
    name: 'Railway Lines',
    label: 'Railway Lines, Solapur',
    subtitle: 'Solapur Junction & Station Road',
    latitude: 17.6744,
    longitude: 75.9102,
  ),
  SolapurArea(
    name: 'Kegaon',
    label: 'Kegaon, Solapur',
    subtitle: 'Pune-Solapur Highway North Belt',
    latitude: 17.7176,
    longitude: 75.8473,
  ),
  SolapurArea(
    name: 'Bale',
    label: 'Bale, Solapur',
    subtitle: 'Solapur North Ring Road',
    latitude: 17.6946,
    longitude: 75.8758,
  ),
];

const _prefLocationLabel = 'solapur_selected_location_label';
const _prefLocationLat = 'solapur_selected_location_lat';
const _prefLocationLng = 'solapur_selected_location_lng';
const _prefRecentLocations = 'solapur_recent_locations';

final userLocationProvider =
    StateProvider<String>((ref) => AppConstants.defaultLocationLabel);

final recentLocationsProvider =
    StateProvider<List<String>>((ref) => const []);

Future<void> loadSavedSolapurLocation(WidgetRef ref) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final savedLabel = prefs.getString(_prefLocationLabel);
    final savedLat = prefs.getDouble(_prefLocationLat);
    final savedLng = prefs.getDouble(_prefLocationLng);
    final savedRecent = prefs.getStringList(_prefRecentLocations);

    if (savedRecent != null && savedRecent.isNotEmpty) {
      ref.read(recentLocationsProvider.notifier).state = savedRecent;
    }
    if (savedLabel != null && savedLabel.trim().isNotEmpty) {
      ref.read(userLocationProvider.notifier).state = savedLabel;
      if (savedLat != null && savedLng != null) {
        final current = ref.read(turfFilterProvider);
        ref.read(turfFilterProvider.notifier).update(
              current.copyWith(
                sortBy: 'NEAREST',
                latitude: savedLat,
                longitude: savedLng,
              ),
            );
      }
    }
  } catch (_) {
    // Ignore storage unavailability (e.g. headless test runner).
  }
}

Future<void> applySolapurLocationSelection(
  WidgetRef ref, {
  required String label,
  double? latitude,
  double? longitude,
  bool clearNearest = false,
}) async {
  ref.read(userLocationProvider.notifier).state = label;

  final currentFilter = ref.read(turfFilterProvider);
  if (clearNearest) {
    ref.read(turfFilterProvider.notifier).update(
          currentFilter.copyWith(
            sortBy: 'NEWEST',
            clearLocation: true,
          ),
        );
  } else if (latitude != null && longitude != null) {
    ref.read(turfFilterProvider.notifier).update(
          currentFilter.copyWith(
            sortBy: 'NEAREST',
            latitude: latitude,
            longitude: longitude,
          ),
        );
  }

  if (label != AppConstants.defaultLocationLabel) {
    final currentRecent = ref.read(recentLocationsProvider);
    final updated = [
      label,
      ...currentRecent.where((item) => item.toLowerCase() != label.toLowerCase()),
    ].take(3).toList();
    ref.read(recentLocationsProvider.notifier).state = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefRecentLocations, updated);
    } catch (_) {}
  }

  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefLocationLabel, label);
    if (clearNearest || latitude == null || longitude == null) {
      await prefs.remove(_prefLocationLat);
      await prefs.remove(_prefLocationLng);
    } else {
      await prefs.setDouble(_prefLocationLat, latitude);
      await prefs.setDouble(_prefLocationLng, longitude);
    }
  } catch (_) {}
}

String _formatPlacemarkForSolapur(Placemark place) {
  final candidates = [
    place.subLocality,
    place.thoroughfare,
    place.name,
  ];
  String area = '';
  for (final c in candidates) {
    final trimmed = c?.trim() ?? '';
    if (trimmed.isNotEmpty &&
        trimmed.toLowerCase() != 'unnamed road' &&
        !RegExp(r'^\d+$').hasMatch(trimmed)) {
      area = trimmed;
      break;
    }
  }
  final cityRaw = (place.locality ?? place.subAdministrativeArea ?? '').trim();
  final city = cityRaw.isNotEmpty ? cityRaw : AppConstants.defaultCity;

  if (area.isEmpty || area.toLowerCase() == city.toLowerCase()) {
    return '$city, MH';
  }
  return '$area, $city';
}

Future<String?> detectCurrentSolapurLocation(
  BuildContext context,
  WidgetRef ref, {
  bool requestPermission = true,
  bool showFeedback = true,
}) async {
  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (showFeedback && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Please turn on GPS/Location in device settings.'),
            action: SnackBarAction(
              label: 'SETTINGS',
              textColor: Colors.white,
              onPressed: () => Geolocator.openLocationSettings(),
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 5),
          ),
        );
      }
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      if (showFeedback && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permission denied.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.error,
          ),
        );
      }
      return null;
    }

    if (permission == LocationPermission.deniedForever) {
      if (showFeedback && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Location permissions are permanently denied. Enable in app settings.',
            ),
            action: SnackBarAction(
              label: 'SETTINGS',
              textColor: Colors.white,
              onPressed: () => Geolocator.openAppSettings(),
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 5),
          ),
        );
      }
      return null;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    String detectedLabel = AppConstants.defaultLocationLabel;
    try {
      final placemarks =
          await placemarkFromCoordinates(position.latitude, position.longitude);
      if (placemarks.isNotEmpty) {
        detectedLabel = _formatPlacemarkForSolapur(placemarks.first);
      }
    } catch (_) {
      detectedLabel = 'Current Location, Solapur';
    }

    await applySolapurLocationSelection(
      ref,
      label: detectedLabel,
      latitude: position.latitude,
      longitude: position.longitude,
    );
    return detectedLabel;
  } catch (e) {
    if (showFeedback && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.error,
        ),
      );
    }
    return null;
  }
}

class SolapurLocationSheet extends ConsumerStatefulWidget {
  const SolapurLocationSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SolapurLocationSheet(),
    );
  }

  @override
  ConsumerState<SolapurLocationSheet> createState() =>
      _SolapurLocationSheetState();
}

class _SolapurLocationSheetState extends ConsumerState<SolapurLocationSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  bool _detectingGps = false;
  bool _resolvingCustom = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectGps() async {
    if (_detectingGps) return;
    HapticFeedback.lightImpact();
    setState(() => _detectingGps = true);

    final detected = await detectCurrentSolapurLocation(
      context,
      ref,
      requestPermission: true,
      showFeedback: true,
    );

    if (!mounted) return;
    setState(() => _detectingGps = false);

    if (detected != null) {
      HapticFeedback.mediumImpact();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Location set to $detected'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.primaryDark,
        ),
      );
    }
  }

  Future<void> _selectArea(SolapurArea area) async {
    HapticFeedback.selectionClick();
    await applySolapurLocationSelection(
      ref,
      label: area.label,
      latitude: area.latitude,
      longitude: area.longitude,
      clearNearest: area.isAllSolapur,
    );
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          area.isAllSolapur
              ? 'Showing all turfs across Solapur'
              : 'Sorting nearest turfs around ${area.name}, Solapur',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryDark,
      ),
    );
  }

  Future<void> _selectRecent(String recentLabel) async {
    final known = kSolapurAreas.where(
      (a) => a.label.toLowerCase() == recentLabel.toLowerCase(),
    );
    if (known.isNotEmpty) {
      await _selectArea(known.first);
      return;
    }
    await _selectCustomQuery(recentLabel.split(',').first.trim());
  }

  Future<void> _selectCustomQuery(String raw) async {
    final cleaned = raw.trim();
    if (cleaned.isEmpty || _resolvingCustom) return;
    HapticFeedback.selectionClick();
    setState(() => _resolvingCustom = true);

    double? lat;
    double? lng;
    try {
      final results = await locationFromAddress('$cleaned, Solapur, Maharashtra');
      if (results.isNotEmpty) {
        lat = results.first.latitude;
        lng = results.first.longitude;
      }
    } catch (_) {
      // Fallback to Solapur center coordinates when geocoder is unavailable.
      lat = 17.6599;
      lng = 75.9064;
    }

    final formattedLabel = cleaned.toLowerCase().contains('solapur')
        ? cleaned
        : '$cleaned, Solapur';

    await applySolapurLocationSelection(
      ref,
      label: formattedLabel,
      latitude: lat,
      longitude: lng,
    );

    if (!mounted) return;
    setState(() => _resolvingCustom = false);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Area set to $formattedLabel'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryDark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLocation = ref.watch(userLocationProvider);
    final recentLocations = ref.watch(recentLocationsProvider);
    final q = _query.trim().toLowerCase();

    final filteredAreas = q.isEmpty
        ? kSolapurAreas
        : kSolapurAreas.where((a) {
            return a.name.toLowerCase().contains(q) ||
                a.subtitle.toLowerCase().contains(q);
          }).toList();

    final hasExactAreaMatch = kSolapurAreas.any(
      (a) => a.name.toLowerCase() == q || a.label.toLowerCase() == q,
    );

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetHeight = MediaQuery.of(context).size.height * 0.88;

    return SafeArea(
      top: false,
      child: Container(
        height: sheetHeight,
        padding: EdgeInsets.only(bottom: bottomInset),
        decoration: const BoxDecoration(
          color: AppColors.backgroundLight,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Gap(12),
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.dividerLight,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select a location',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryLight,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Gap(2),
                        Text(
                          'Exclusively serving Solapur, Maharashtra',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondaryLight,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_rounded,
                            size: 13, color: AppColors.primaryDark),
                        Gap(4),
                        Text(
                          'SOLAPUR',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textSecondaryLight),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // ── Search Box (Zomato/Blinkit style) ─────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty && filteredAreas.isEmpty) {
                    _selectCustomQuery(v);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Search area, chowk or landmark in Solapur',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textHint,
                  ),
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: AppColors.primary),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.dividerLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.dividerLight),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 1.4),
                  ),
                ),
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  // ── GPS Current Location Action Card ──────────────────────
                  Material(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: _detectingGps ? null : _selectGps,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer
                                    .withValues(alpha: 0.65),
                                shape: BoxShape.circle,
                              ),
                              child: _detectingGps
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.my_location_rounded,
                                      color: AppColors.primary,
                                      size: 20,
                                    ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Use current location',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                  const Gap(2),
                                  Text(
                                    _detectingGps
                                        ? 'Fetching precise GPS coordinates...'
                                        : 'Detect GPS & show nearest turfs in Solapur',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondaryLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── Custom Search Fallback Tile ───────────────────────────
                  if (q.isNotEmpty && !hasExactAreaMatch) ...[
                    const Gap(12),
                    Material(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.dividerLight),
                        ),
                        leading: _resolvingCustom
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : const Icon(Icons.add_location_alt_outlined,
                                color: AppColors.primary),
                        title: Text(
                          'Use "${_query.trim()}, Solapur"',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: const Text(
                          'Set custom Solapur locality',
                          style: TextStyle(fontSize: 12),
                        ),
                        onTap: _resolvingCustom
                            ? null
                            : () => _selectCustomQuery(_query),
                      ),
                    ),
                  ],

                  // ── Recent Locations ──────────────────────────────────────
                  if (q.isEmpty && recentLocations.isNotEmpty) ...[
                    const Gap(20),
                    const Text(
                      'RECENTLY USED',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: AppColors.textHint,
                      ),
                    ),
                    const Gap(8),
                    ...recentLocations.map((recent) {
                      final isSelected = recent.toLowerCase() ==
                          currentLocation.toLowerCase();
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 0),
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariantLight,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.history_rounded,
                            size: 18,
                            color: AppColors.textSecondaryLight,
                          ),
                        ),
                        title: Text(
                          recent,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: AppColors.textPrimaryLight,
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle_rounded,
                                color: AppColors.primary, size: 20)
                            : null,
                        onTap: () => _selectRecent(recent),
                      );
                    }),
                  ],

                  // ── Popular Areas in Solapur ──────────────────────────────
                  const Gap(20),
                  Text(
                    q.isEmpty ? 'POPULAR AREAS IN SOLAPUR' : 'MATCHING AREAS',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: AppColors.textHint,
                    ),
                  ),
                  const Gap(8),
                  if (filteredAreas.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No preset Solapur locality matches. Tap "Use custom locality" above.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondaryLight,
                        ),
                      ),
                    )
                  else
                    ...filteredAreas.map((area) {
                      final isSelected = area.label.toLowerCase() ==
                          currentLocation.toLowerCase();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryContainer.withValues(alpha: 0.35)
                              : AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.45)
                                : AppColors.dividerLight,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 2),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.surfaceVariantLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              area.isAllSolapur
                                  ? Icons.explore_outlined
                                  : Icons.location_on_outlined,
                              size: 18,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.primaryDark,
                            ),
                          ),
                          title: Text(
                            area.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.textPrimaryLight,
                            ),
                          ),
                          subtitle: Text(
                            area.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryLight,
                            ),
                          ),
                          trailing: isSelected
                              ? const Icon(Icons.check_circle_rounded,
                                  color: AppColors.primary)
                              : const Icon(Icons.north_west_rounded,
                                  size: 16, color: AppColors.textHint),
                          onTap: () => _selectArea(area),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
