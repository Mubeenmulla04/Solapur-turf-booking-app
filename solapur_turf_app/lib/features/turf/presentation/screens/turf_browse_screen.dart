import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/notifications_sheet.dart';
import '../../../../core/widgets/solapur_location_sheet.dart';
import '../../domain/entities/turf_listing.dart';
import '../providers/turf_provider.dart';

class TurfBrowseScreen extends ConsumerStatefulWidget {
  const TurfBrowseScreen({super.key});

  @override
  ConsumerState<TurfBrowseScreen> createState() => _TurfBrowseScreenState();
}

class _TurfBrowseScreenState extends ConsumerState<TurfBrowseScreen> {
  final _searchCtrl = TextEditingController();

  final List<String> _sportsCategories = [
    'FOOTBALL',
    'BOX_CRICKET',
    'BASKETBALL',
    'TENNIS',
    'BADMINTON',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(turfFilterProvider);
    final turfsAsync = ref.watch(turfsProvider);
    final location = ref.watch(userLocationProvider);

    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final isDark = AppColors.isDark(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(turfsProvider),
          color: accent,
          child: CustomScrollView(
            slivers: [
              // ── 1. Header ────────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (context.canPop()) ...[
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: inkPrimary,
                            size: 20,
                          ),
                          onPressed: () => context.pop(),
                        ),
                        const Gap(8),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: () => SolapurLocationSheet.show(context),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      color: accent, size: 16),
                                  const Gap(4),
                                  Flexible(
                                    child: Text(
                                      location,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: inkSecondary,
                                      ),
                                    ),
                                  ),
                                  const Gap(4),
                                  Icon(Icons.keyboard_arrow_down_rounded,
                                      color: accent, size: 16),
                                ],
                              ),
                            ),
                            const Gap(4),
                            Text(
                              'Browse turfs',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w500,
                                height: 1.15,
                                color: inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Gap(12),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: hairline),
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.notifications_none_rounded,
                            size: 20,
                            color: inkPrimary,
                          ),
                          onPressed: () =>
                              NotificationsBottomSheet.show(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── 2. Search Bar ────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => ref.read(turfFilterProvider.notifier).update(
                          filter.copyWith(
                            search: v.isEmpty ? null : v,
                            clearSearch: v.isEmpty,
                          ),
                        ),
                    decoration: InputDecoration(
                      hintText: 'Search turfs or sports',
                      hintStyle: TextStyle(color: inkMuted, fontSize: 14),
                      prefixIcon:
                          Icon(Icons.search_rounded, size: 18, color: inkMuted),
                      suffixIcon: IconButton(
                        icon: Icon(Icons.tune_rounded, size: 18, color: accent),
                        onPressed: () => _showFilterSheet(context, filter),
                      ),
                      fillColor: cardSurface,
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: Gap(20)),

              // ── 3. Sport Filter Chips ────────────────────────────────────
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: _sportsCategories.length,
                    separatorBuilder: (_, __) => const Gap(8),
                    itemBuilder: (context, index) {
                      final sport = _sportsCategories[index];
                      final isSelected = filter.sportType == sport;
                      return GestureDetector(
                        onTap: () {
                          ref.read(turfFilterProvider.notifier).update(
                                filter.copyWith(
                                  sportType: isSelected ? null : sport,
                                  clearSportType: isSelected,
                                ),
                              );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? accent : cardSurface,
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                            border: Border.all(
                              color: isSelected ? accent : hairline,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            AppFormatters.toTitleCase(sport),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: isSelected
                                  ? (isDark
                                      ? AppColors.backgroundDark
                                      : Colors.white)
                                  : inkSecondary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: Gap(24)),

              // ── 4. Section Header ────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Available turfs',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: inkPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          ref.read(turfFilterProvider.notifier).reset();
                        },
                        child: const Text('See All'),
                      ),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: Gap(12)),

              // ── 5. Turfs List ────────────────────────────────────────────
              turfsAsync.when(
                loading: () => const SliverFillRemaining(
                  child: AppLoadingIndicator(message: 'Loading turfs'),
                ),
                error: (e, _) => SliverFillRemaining(
                  child: AppErrorWidget(
                    message: e is Failure ? e.userMessage : e.toString(),
                    onRetry: () => ref.invalidate(turfsProvider),
                  ),
                ),
                data: (turfs) => turfs.isEmpty
                    ? const SliverFillRemaining(
                        child: EmptyStateWidget(
                          icon: Icons.sports_soccer_outlined,
                          title: 'No turfs found',
                          subtitle: 'Try adjusting your filters or area',
                        ),
                      )
                    : SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: _TurfCard(turf: turfs[index]),
                              );
                            },
                            childCount: turfs.length,
                          ),
                        ),
                      ),
              ),
              const SliverToBoxAdapter(child: Gap(32)),
            ],
          ),
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext ctx, TurfFilterState filter) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterSheet(current: filter),
    );
  }
}

class _TurfCard extends StatelessWidget {
  final TurfListing turf;
  const _TurfCard({required this.turf});

  @override
  Widget build(BuildContext context) {
    final imageUrl =
        turf.imageUrls?.isNotEmpty == true ? turf.imageUrls!.first : null;
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: turf.isFeatured
              ? AppColors.warning.withValues(alpha: 0.65)
              : hairline,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () => context.push('/user/turf/${turf.turfId}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.card),
                ),
                child: Stack(
                  children: [
                    imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) =>
                                _TurfImagePlaceholder(sport: turf.sportType.label),
                          )
                        : _TurfImagePlaceholder(sport: turf.sportType.label),
                    if (turf.isFeatured)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.textPrimaryLight,
                            borderRadius: BorderRadius.circular(AppRadii.tag),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.6),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.workspace_premium_outlined,
                                  size: 14, color: AppColors.warning),
                              Gap(4),
                              Text(
                                'Featured',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            turf.turfName,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w500,
                              color: inkPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Gap(8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft(context),
                            borderRadius: BorderRadius.circular(AppRadii.tag),
                          ),
                          child: Text(
                            turf.sportType.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Gap(8),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 16, color: inkSecondary),
                        const Gap(4),
                        Expanded(
                          child: Text(
                            '${turf.city}, ${turf.state}',
                            style: TextStyle(
                              fontSize: 13,
                              color: inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Gap(16),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 16, color: AppColors.warning),
                        const Gap(4),
                        Text(
                          turf.ratingAverage.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            fontFeatures: kTabularNums,
                            color: inkPrimary,
                          ),
                        ),
                        Text(
                          ' (${turf.totalReviews} reviews)',
                          style: TextStyle(
                            fontSize: 12,
                            fontFeatures: kTabularNums,
                            color: inkMuted,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          AppFormatters.formatCurrency(turf.hourlyRate),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabularNums,
                            color: accent,
                          ),
                        ),
                        Text(
                          ' / hr',
                          style: TextStyle(fontSize: 12, color: inkSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TurfImagePlaceholder extends StatelessWidget {
  final String sport;
  const _TurfImagePlaceholder({required this.sport});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    return Container(
      height: 160,
      width: double.infinity,
      color: AppColors.accentSoft(context),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.stadium_outlined, size: 36, color: accent),
          const Gap(8),
          Text(
            sport,
            style: TextStyle(
              color: accent,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  final TurfFilterState current;
  const _FilterSheet({required this.current});

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late String? _sport;
  late String? _city;
  late String _sort;

  @override
  void initState() {
    super.initState();
    _sport = widget.current.sportType;
    _city = widget.current.city;
    _sort = widget.current.sortBy;
  }

  @override
  Widget build(BuildContext context) {
    const sorts = ['NEWEST', 'PRICE_ASC', 'PRICE_DESC', 'RATING_DESC', 'NEAREST'];
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom + 24;
    final accent = AppColors.accent(context);

    return Container(
      padding: EdgeInsets.fromLTRB(24, 24, 24, bottomPadding),
      decoration: BoxDecoration(
        color: AppColors.canvas(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.panel),
        ),
        border: Border(top: BorderSide(color: AppColors.hairline(context))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Sort and filter',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  setState(() {
                    _sport = null;
                    _city = null;
                    _sort = 'NEWEST';
                  });
                },
                child: const Text('Reset'),
              ),
            ],
          ),
          const Gap(20),
          Text(
            'Sort by',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: AppColors.inkSecondary(context),
            ),
          ),
          const Gap(12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: sorts
                .map(
                  (s) => ChoiceChip(
                    label: Text(AppFormatters.toTitleCase(s)),
                    selected: _sort == s,
                    onSelected: (_) => setState(() => _sort = s),
                    backgroundColor: AppColors.raised(context),
                    selectedColor: AppColors.accentSoft(context),
                    labelStyle: TextStyle(
                      color:
                          _sort == s ? accent : AppColors.inkPrimary(context),
                      fontWeight:
                          _sort == s ? FontWeight.w500 : FontWeight.w400,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: BorderSide(
                        color: _sort == s
                            ? accent
                            : AppColors.hairline(context),
                      ),
                    ),
                    elevation: 0,
                  ),
                )
                .toList(),
          ),
          const Gap(24),
          ElevatedButton(
            onPressed: () async {
              double? lat;
              double? lng;
              if (_sort == 'NEAREST') {
                try {
                  final serviceEnabled =
                      await Geolocator.isLocationServiceEnabled();
                  if (!serviceEnabled) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Enable location services to find nearest turfs.',
                          ),
                          backgroundColor: AppColors.negative(context),
                        ),
                      );
                    }
                    return;
                  }
                  var permission = await Geolocator.checkPermission();
                  if (permission == LocationPermission.denied) {
                    permission = await Geolocator.requestPermission();
                    if (permission == LocationPermission.denied) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Location permission denied.'),
                            backgroundColor: AppColors.negative(context),
                          ),
                        );
                      }
                      return;
                    }
                  }
                  if (permission == LocationPermission.deniedForever) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Location permissions are permanently denied. Enable in app settings.',
                          ),
                          backgroundColor: AppColors.negative(context),
                        ),
                      );
                    }
                    return;
                  }

                  final position = await Geolocator.getCurrentPosition(
                    locationSettings: const LocationSettings(
                      accuracy: LocationAccuracy.high,
                    ),
                  );
                  lat = position.latitude;
                  lng = position.longitude;
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to get location: $e'),
                        backgroundColor: AppColors.negative(context),
                      ),
                    );
                  }
                  return;
                }
              }

              ref.read(turfFilterProvider.notifier).update(
                    TurfFilterState(
                      search: ref.read(turfFilterProvider).search,
                      sportType: _sport,
                      city: _city,
                      sortBy: _sort,
                      latitude: lat,
                      longitude: lng,
                    ),
                  );
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Apply Changes'),
          ),
          const Gap(12),
        ],
      ),
    );
  }
}
