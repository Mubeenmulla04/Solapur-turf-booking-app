import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/notifications_sheet.dart';
import '../../../../core/widgets/solapur_location_sheet.dart';
import '../../../booking/domain/entities/booking.dart';
import '../../../booking/presentation/providers/booking_provider.dart';
import '../../../tournaments/data/models/tournament_model.dart';
import '../../../tournaments/domain/entities/tournament.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import '../../../turf/presentation/providers/turf_provider.dart';

final _homeTournamentsProvider =
    FutureProvider.autoDispose<List<Tournament>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/tournaments');
    final raw = res.data is Map ? res.data['data'] : res.data;
    final list = raw is Map && raw['content'] is List
        ? raw['content'] as List
        : (raw is List ? raw : const []);
    return list
        .take(5)
        .map((j) => TournamentModel.fromJson(j as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

final _hasPromptedLocationProvider = StateProvider<bool>((ref) => false);

class UserHomeScreen extends ConsumerStatefulWidget {
  const UserHomeScreen({super.key});

  @override
  ConsumerState<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends ConsumerState<UserHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptLocation();
    });
  }

  Future<void> _checkAndPromptLocation() async {
    await loadSavedSolapurLocation(ref);
    if (!mounted) return;
    final hasSavedArea =
        ref.read(userLocationProvider) != AppConstants.defaultLocationLabel;

    final hasPrompted = ref.read(_hasPromptedLocationProvider);
    if (!hasPrompted) {
      ref.read(_hasPromptedLocationProvider.notifier).state = true;
      if (hasSavedArea) return;

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final permission = await Geolocator.checkPermission();

      if (serviceEnabled &&
          (permission == LocationPermission.always ||
              permission == LocationPermission.whileInUse)) {
        await _fetchLocationSilently();
        return;
      }

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _showSmartLocationPrompt(context, ref);
        }
      });
    }
  }

  Future<void> _fetchLocationSilently() async {
    await detectCurrentSolapurLocation(
      context,
      ref,
      requestPermission: false,
      showFeedback: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(userLocationProvider);
    final cityOnly = location.split(',').first.trim();

    final turfsAsync = ref.watch(turfsProvider);
    final bookingsAsync = ref.watch(myBookingsProvider);
    final tournsAsync = ref.watch(_homeTournamentsProvider);

    final activeBookings = bookingsAsync.valueOrNull?.where((b) {
      if (b.bookingStatus != BookingStatus.confirmed &&
          b.bookingStatus != BookingStatus.pending) {
        return false;
      }
      try {
        final t = b.endTime.split(':').length == 2
            ? '${b.endTime}:00'
            : b.endTime;
        return DateTime.parse('${b.bookingDate} $t').isAfter(DateTime.now());
      } catch (_) {
        return true;
      }
    }).toList();

    activeBookings?.sort((a, b) {
      try {
        final aT = a.startTime.split(':').length == 2
            ? '${a.startTime}:00'
            : a.startTime;
        final bT = b.startTime.split(':').length == 2
            ? '${b.startTime}:00'
            : b.startTime;
        return DateTime.parse('${a.bookingDate} $aT')
            .compareTo(DateTime.parse('${b.bookingDate} $bT'));
      } catch (_) {
        return 0;
      }
    });

    final nextBooking = activeBookings?.firstOrNull;
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: SafeArea(
          child: RefreshIndicator(
            color: accent,
            onRefresh: () async {
              ref.invalidate(turfsProvider);
              ref.invalidate(myBookingsProvider);
              ref.invalidate(_homeTournamentsProvider);
            },
            child: CustomScrollView(
              slivers: [
                // ── Header ─────────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  SolapurLocationSheet.show(context);
                                },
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
                                'Book a pitch in Solapur',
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
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              NotificationsBottomSheet.show(context);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Search Trigger ─────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        context.push('/user/browse');
                      },
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: hairline),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded,
                                color: inkMuted, size: 18),
                            const Gap(12),
                            Expanded(
                              child: Text(
                                'Search turfs in $cityOnly',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: inkMuted,
                                ),
                              ),
                            ),
                            Icon(Icons.tune_rounded, color: accent, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // ── Next Booking Match Pass ────────────────────────────────
                if (nextBooking != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: _NextBookingBanner(booking: nextBooking),
                    ),
                  ),

                // ── Quick Actions ──────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick actions',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                        const Gap(12),
                        Row(
                          children: [
                            Expanded(
                              child: _QuickActionCard(
                                icon: Icons.account_balance_wallet_outlined,
                                label: 'Wallet',
                                onTap: () => context.push('/user/wallet'),
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: _QuickActionCard(
                                icon: Icons.receipt_long_outlined,
                                label: 'Bookings',
                                onTap: () => context.push('/user/bookings'),
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: _QuickActionCard(
                                icon: Icons.groups_outlined,
                                label: 'Squads',
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  _showSquadOptions(context);
                                },
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: _QuickActionCard(
                                icon: Icons.emoji_events_outlined,
                                label: 'Tourneys',
                                onTap: () => context.push('/user/tournaments'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Featured Turfs Carousel ────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 0, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Featured turfs',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: inkPrimary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => context.push('/user/browse'),
                                child: const Text('See all'),
                              ),
                            ],
                          ),
                        ),
                        const Gap(12),
                        turfsAsync.when(
                          loading: () => SizedBox(
                            height: 220,
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: accent,
                              ),
                            ),
                          ),
                          error: (e, _) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: cardSurface,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.card),
                                border: Border.all(color: hairline),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.error_outline_rounded,
                                      color: AppColors.negative(context),
                                      size: 18),
                                  const Gap(10),
                                  Expanded(
                                    child: Text(
                                      e is Failure
                                          ? e.userMessage
                                          : 'Could not load featured turfs',
                                      style: TextStyle(
                                          fontSize: 13, color: inkSecondary),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        ref.invalidate(turfsProvider),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          data: (turfs) {
                            var localTurfs = turfs
                                .where((t) =>
                                    t.city
                                        .toLowerCase()
                                        .contains(cityOnly.toLowerCase()) ||
                                    cityOnly
                                        .toLowerCase()
                                        .contains(t.city.toLowerCase()))
                                .toList();
                            if (localTurfs.isEmpty) {
                              localTurfs = turfs.toList();
                            }
                            if (localTurfs.isEmpty) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: EmptyStateWidget(
                                  icon: Icons.sports_soccer_outlined,
                                  title: 'No turfs found',
                                  subtitle: 'Check back soon for listed pitches',
                                  actionLabel: 'Browse All Turfs',
                                  onAction: () => context.push('/user/browse'),
                                ),
                              );
                            }
                            return SizedBox(
                              height: 244,
                              child: ListView.separated(
                                padding: const EdgeInsets.only(right: 20),
                                scrollDirection: Axis.horizontal,
                                itemCount: localTurfs.take(6).length,
                                separatorBuilder: (_, __) => const Gap(12),
                                itemBuilder: (context, i) =>
                                    _FeaturedTurfCard(turf: localTurfs[i]),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Upcoming Tournaments ───────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Upcoming tournaments',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: inkPrimary,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  context.push('/user/tournaments'),
                              child: const Text('View all'),
                            ),
                          ],
                        ),
                        const Gap(12),
                        tournsAsync.when(
                          loading: () => Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: accent,
                              ),
                            ),
                          ),
                          error: (_, __) => Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardSurface,
                              borderRadius:
                                  BorderRadius.circular(AppRadii.card),
                              border: Border.all(color: hairline),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline_rounded,
                                    color: AppColors.negative(context),
                                    size: 18),
                                const Gap(10),
                                Expanded(
                                  child: Text(
                                    'Could not load tournaments',
                                    style: TextStyle(
                                        fontSize: 13, color: inkSecondary),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      ref.invalidate(_homeTournamentsProvider),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                          data: (list) {
                            final upcoming = list
                                .where((t) =>
                                    t.status == TournamentStatus.upcoming)
                                .take(3)
                                .toList();
                            if (upcoming.isEmpty) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'No upcoming tournaments scheduled',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: inkSecondary,
                                  ),
                                ),
                              );
                            }
                            return Column(
                              children: upcoming
                                  .map((t) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: _TournamentListTile(t: t),
                                      ))
                                  .toList(),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: Gap(48)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSmartLocationPrompt(BuildContext context, WidgetRef ref) {
    bool isScanning = false;
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setState) {
          final accent = AppColors.accent(ctx);
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.canvas(ctx),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.panel),
              ),
              border: Border(
                top: BorderSide(color: AppColors.hairline(ctx)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Gap(8),
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(ctx),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Center(
                    child: isScanning
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: accent,
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(Icons.my_location_rounded,
                            color: accent, size: 24),
                  ),
                ),
                const Gap(20),
                Text(
                  'Enable location',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(ctx),
                  ),
                ),
                const Gap(8),
                Text(
                  'Detect your Solapur neighborhood to sort nearest venues.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.inkSecondary(ctx),
                    height: 1.45,
                  ),
                ),
                const Gap(24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isScanning
                        ? null
                        : () async {
                            HapticFeedback.lightImpact();
                            setState(() => isScanning = true);

                            final detected = await detectCurrentSolapurLocation(
                              context,
                              ref,
                              requestPermission: true,
                              showFeedback: true,
                            );

                            if (!ctx.mounted) return;
                            if (detected != null) {
                              HapticFeedback.heavyImpact();
                              Navigator.pop(ctx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Location set to $detected'),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            } else {
                              setState(() => isScanning = false);
                            }
                          },
                    child: Text(
                        isScanning ? 'Detecting location' : 'Use GPS location'),
                  ),
                ),
                const Gap(8),
                TextButton(
                  onPressed: isScanning
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          Navigator.pop(ctx);
                        },
                  child: const Text('Not now'),
                ),
                const Gap(8),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSquadOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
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
              'Squads',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(ctx),
              ),
            ),
            const Gap(4),
            Text(
              'Manage your teams or join with an invite code',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSecondary(ctx),
              ),
            ),
            const Gap(20),
            _SquadSheetTile(
              icon: Icons.add_circle_outline_rounded,
              title: 'Create Squad',
              subtitle: 'Form a new team and invite players',
              onTap: () {
                Navigator.pop(ctx);
                context.push('/user/teams/create');
              },
            ),
            const Gap(8),
            _SquadSheetTile(
              icon: Icons.group_add_outlined,
              title: 'Join Squad',
              subtitle: 'Enter an invite code to join a team',
              onTap: () {
                Navigator.pop(ctx);
                context.push('/user/teams/join');
              },
            ),
            const Gap(8),
            _SquadSheetTile(
              icon: Icons.groups_outlined,
              title: 'My Squads',
              subtitle: 'View and manage your existing teams',
              onTap: () {
                Navigator.pop(ctx);
                context.push('/user/teams');
              },
            ),
            const Gap(16),
          ],
        ),
      ),
    );
  }
}

class _SquadSheetTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SquadSheetTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.accentSoft(context),
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          child: Icon(icon, size: 18, color: AppColors.accent(context)),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 15,
            color: AppColors.inkPrimary(context),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.inkSecondary(context),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: AppColors.inkMuted(context),
        ),
        onTap: onTap,
      ),
    );
  }
}

// ── Next Booking Match Pass (Product Moment) ──────────────────────────────────

class _NextBookingBanner extends StatelessWidget {
  final Booking booking;
  const _NextBookingBanner({required this.booking});

  @override
  Widget build(BuildContext context) {
    final date = _formatDate(booking.bookingDate);
    final isDark = AppColors.isDark(context);
    final cardBg = isDark ? AppColors.surfaceDark : AppColors.textPrimaryLight;
    final hairline = isDark ? AppColors.dividerDark : const Color(0xFF2B2E29);

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: () => context.push('/user/bookings'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: hairline),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: const Icon(Icons.sports_soccer_rounded,
                  color: AppColors.primaryLight, size: 20),
            ),
            const Gap(16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const Gap(6),
                      const Text(
                        'Upcoming match',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.primaryLight,
                        ),
                      ),
                    ],
                  ),
                  const Gap(4),
                  Text(
                    booking.turfName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimaryDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Gap(4),
                  Text(
                    '$date · ${AppFormatters.formatTimeString(booking.startTime)}–${AppFormatters.formatTimeString(booking.endTime)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontFeatures: kTabularNums,
                      color: AppColors.textSecondaryDark,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                size: 20, color: AppColors.textSecondaryDark),
          ],
        ),
      ),
    );
  }

  String _formatDate(String date) {
    try {
      final d = DateTime.parse(date);
      return DateFormat('EEE, d MMM').format(d);
    } catch (_) {
      return date;
    }
  }
}

// ── Quick Action Card ─────────────────────────────────────────────────────────

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Column(
        children: [
          Container(
            width: double.infinity,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.cardSurface(context),
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: AppColors.hairline(context)),
            ),
            child: Icon(icon, color: AppColors.accent(context), size: 20),
          ),
          const Gap(8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.inkPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Featured Turf Card (Horizontal Carousel) ──────────────────────────────────

class _FeaturedTurfCard extends StatelessWidget {
  final TurfListing turf;
  const _FeaturedTurfCard({required this.turf});

  @override
  Widget build(BuildContext context) {
    final imageUrl =
        turf.imageUrls?.isNotEmpty == true ? turf.imageUrls!.first : null;
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        context.push('/user/turf/${turf.turfId}');
      },
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.card),
              ),
              child: SizedBox(
                height: 116,
                width: double.infinity,
                child: imageUrl != null
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) =>
                            _placeholder(context, turf.sportType.label),
                      )
                    : _placeholder(context, turf.sportType.label),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    turf.turfName,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: inkPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Gap(4),
                  Text(
                    turf.city,
                    style: TextStyle(fontSize: 12, color: inkSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Gap(12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.star_rounded,
                              size: 16, color: AppColors.warning),
                          const Gap(4),
                          Text(
                            turf.ratingAverage.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              fontFeatures: kTabularNums,
                              color: inkPrimary,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${AppFormatters.formatCurrency(turf.hourlyRate)}/hr',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: kTabularNums,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(BuildContext context, String sport) => Container(
        color: AppColors.accentSoft(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.stadium_outlined,
                size: 28, color: AppColors.accent(context)),
            const Gap(4),
            Text(
              sport,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.accent(context),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
}

// ── Tournament Strip Tile ────────────────────────────────────────────────────

class _TournamentListTile extends StatelessWidget {
  final Tournament t;
  const _TournamentListTile({required this.t});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: () {
        HapticFeedback.lightImpact();
        context.push('/user/tournaments/${t.tournamentId}');
      },
      child: Container(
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
                color: AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(Icons.emoji_events_outlined,
                  color: AppColors.warning, size: 18),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: inkPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Gap(4),
                  Text(
                    '${AppFormatters.toTitleCase(t.sportType)} · ${t.entryFee == 0 ? 'Free entry' : '${AppFormatters.formatCurrency(t.entryFee)} entry'}',
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: kTabularNums,
                      color: inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatDate(t.startDate),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFeatures: kTabularNums,
                    color: accent,
                  ),
                ),
                const Gap(4),
                Text(
                  '${t.maxTeams - t.registeredTeams} spots left',
                  style: TextStyle(
                    fontSize: 12,
                    fontFeatures: kTabularNums,
                    color: inkMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String d) {
    try {
      return DateFormat('d MMM').format(DateTime.parse(d));
    } catch (_) {
      return d.isNotEmpty ? d : 'TBA';
    }
  }
}
