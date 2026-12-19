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
              label: 'Settings',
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
              label: 'Settings',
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

    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return SafeArea(
      top: false,
      child: Container(
        height: sheetHeight,
        padding: EdgeInsets.only(bottom: bottomInset),
        decoration: BoxDecoration(
          color: AppColors.canvas(context),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.panel),
          ),
          border: Border(top: BorderSide(color: hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Gap(12),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: hairline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select a location',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                        const Gap(4),
                        Text(
                          'Solapur, Maharashtra',
                          style: TextStyle(
                            fontSize: 13,
                            color: inkSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context),
                      borderRadius: BorderRadius.circular(AppRadii.tag),
                      border: Border.all(color: accent.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_outlined, size: 14, color: accent),
                        const Gap(4),
                        Text(
                          'Solapur only',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 20, color: inkSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // ── Search Box ────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty && filteredAreas.isEmpty) {
                    _selectCustomQuery(v);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Search area, chowk or landmark',
                  hintStyle: TextStyle(fontSize: 14, color: inkMuted),
                  prefixIcon: Icon(Icons.search_rounded, size: 18, color: accent),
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
                  fillColor: cardSurface,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    borderSide: BorderSide(color: hairline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    borderSide: BorderSide(color: hairline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    borderSide: BorderSide(color: accent, width: 1.5),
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
                    color: cardSurface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    child: InkWell(
                      onTap: _detectingGps ? null : _selectGps,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft(context),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.control),
                              ),
                              child: Center(
                                child: _detectingGps
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: accent,
                                        ),
                                      )
                                    : Icon(
                                        Icons.my_location_rounded,
                                        color: accent,
                                        size: 18,
                                      ),
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Use current location',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: accent,
                                    ),
                                  ),
                                  const Gap(4),
                                  Text(
                                    _detectingGps
                                        ? 'Detecting location'
                                        : 'Detect GPS and show nearest turfs in Solapur',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: accent,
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
                      color: cardSurface,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          side: BorderSide(color: hairline),
                        ),
                        leading: _resolvingCustom
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: accent,
                                ),
                              )
                            : Icon(Icons.add_location_alt_outlined,
                                size: 20, color: accent),
                        title: Text(
                          'Use "${_query.trim()}, Solapur"',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                            color: inkPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'Set custom Solapur locality',
                          style: TextStyle(fontSize: 12, color: inkSecondary),
                        ),
                        onTap: _resolvingCustom
                            ? null
                            : () => _selectCustomQuery(_query),
                      ),
                    ),
                  ],

                  // ── Recent Locations ──────────────────────────────────────
                  if (q.isEmpty && recentLocations.isNotEmpty) ...[
                    const Gap(24),
                    Text(
                      'Recently used',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: inkSecondary,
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
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.raised(context),
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                          ),
                          child: Icon(
                            Icons.history_rounded,
                            size: 18,
                            color: inkSecondary,
                          ),
                        ),
                        title: Text(
                          recent,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isSelected ? FontWeight.w500 : FontWeight.w400,
                            color: inkPrimary,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded,
                                color: accent, size: 18)
                            : null,
                        onTap: () => _selectRecent(recent),
                      );
                    }),
                  ],

                  // ── Popular Areas in Solapur ──────────────────────────────
                  const Gap(24),
                  Text(
                    q.isEmpty ? 'Popular areas in Solapur' : 'Matching areas',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: inkSecondary,
                    ),
                  ),
                  const Gap(8),
                  if (filteredAreas.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No preset Solapur locality matches. Tap Use custom locality above.',
                        style: TextStyle(
                          fontSize: 13,
                          color: inkSecondary,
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
                              ? AppColors.accentSoft(context)
                              : cardSurface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(
                            color: isSelected
                                ? accent.withValues(alpha: 0.45)
                                : hairline,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? accent
                                  : AppColors.raised(context),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.control),
                            ),
                            child: Icon(
                              area.isAllSolapur
                                  ? Icons.explore_outlined
                                  : Icons.location_on_outlined,
                              size: 18,
                              color: isSelected
                                  ? (AppColors.isDark(context)
                                      ? AppColors.backgroundDark
                                      : Colors.white)
                                  : accent,
                            ),
                          ),
                          title: Text(
                            area.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: inkPrimary,
                            ),
                          ),
                          subtitle: Text(
                            area.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: inkSecondary,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(Icons.check_circle_rounded,
                                  size: 18, color: accent)
                              : Icon(Icons.north_west_rounded,
                                  size: 16, color: inkMuted),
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
