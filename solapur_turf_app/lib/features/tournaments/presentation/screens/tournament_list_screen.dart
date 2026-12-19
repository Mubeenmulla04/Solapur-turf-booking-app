import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/models/tournament_model.dart';
import '../../domain/entities/tournament.dart';

final _tournamentsProvider =
    FutureProvider.autoDispose<List<Tournament>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/tournaments');
    final raw = res.data is Map ? res.data['data'] : res.data;
    final list = raw is Map && raw['content'] is List
        ? raw['content'] as List
        : (raw is List ? raw : const []);
    return list
        .map((j) => TournamentModel.fromJson(j as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class TournamentListScreen extends ConsumerStatefulWidget {
  const TournamentListScreen({super.key});

  @override
  ConsumerState<TournamentListScreen> createState() =>
      _TournamentListScreenState();
}

class _TournamentListScreenState extends ConsumerState<TournamentListScreen> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final tournsAsync = ref.watch(_tournamentsProvider);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(_tournamentsProvider),
            color: accent,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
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
                                const Gap(12),
                              ],
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Solapur fixtures',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: accent,
                                    ),
                                  ),
                                  const Gap(4),
                                  Text(
                                    'Tournaments',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w500,
                                      color: inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: cardSurface,
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                            border: Border.all(color: hairline),
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Active competitions summary',
                            icon: const Icon(Icons.emoji_events_outlined,
                                size: 18, color: AppColors.warning),
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              final count = ref
                                      .read(_tournamentsProvider)
                                      .valueOrNull
                                      ?.length ??
                                  0;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    count > 0
                                        ? '$count tournaments loaded. Tap an event for brackets and standings.'
                                        : 'Open a tournament to view brackets and standings.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  margin: const EdgeInsets.all(16),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 36,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      children: ['All', 'Upcoming', 'Ongoing', 'High Prize']
                          .map(
                            (filter) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _FilterPill(
                                label: filter,
                                isSelected: _selectedFilter == filter,
                                onTap: () =>
                                    setState(() => _selectedFilter = filter),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: Gap(20)),

                tournsAsync.when(
                  loading: () => SliverFillRemaining(
                    child: Center(
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: accent),
                    ),
                  ),
                  error: (e, _) => SliverFillRemaining(
                    child: AppErrorWidget(
                      message: e is Failure ? e.userMessage : e.toString(),
                      onRetry: () => ref.invalidate(_tournamentsProvider),
                    ),
                  ),
                  data: (list) {
                    var filteredList = list;
                    if (_selectedFilter == 'Upcoming') {
                      filteredList = list
                          .where((t) => t.status == TournamentStatus.upcoming)
                          .toList();
                    } else if (_selectedFilter == 'Ongoing') {
                      filteredList = list
                          .where((t) => t.status == TournamentStatus.ongoing)
                          .toList();
                    } else if (_selectedFilter == 'High Prize') {
                      filteredList = list
                          .where((t) => (t.prizePool ?? 0) >= 5000)
                          .toList();
                    }

                    if (filteredList.isEmpty) {
                      return const SliverFillRemaining(
                        child: EmptyStateWidget(
                          icon: Icons.emoji_events_outlined,
                          title: 'No tournaments found',
                          subtitle: 'Check back later or adjust filters.',
                        ),
                      );
                    }

                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) => Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _PremiumTournamentCard(
                                tournament: filteredList[i]),
                          ),
                          childCount: filteredList.length,
                        ),
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: Gap(40)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final isDark = AppColors.isDark(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? accent : AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: isSelected ? accent : AppColors.hairline(context),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected
                ? (isDark ? AppColors.backgroundDark : Colors.white)
                : AppColors.inkSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _PremiumTournamentCard extends StatelessWidget {
  final Tournament tournament;
  const _PremiumTournamentCard({required this.tournament});

  Color _statusColor(BuildContext context) => switch (tournament.status) {
        TournamentStatus.upcoming => AppColors.accent(context),
        TournamentStatus.ongoing => AppColors.warning,
        TournamentStatus.completed => AppColors.inkSecondary(context),
        TournamentStatus.cancelled => AppColors.negative(context),
      };

  @override
  Widget build(BuildContext context) {
    final isUpcoming = tournament.status == TournamentStatus.upcoming;
    final spotsLeft = tournament.maxTeams - tournament.registeredTeams;
    final isDark = AppColors.isDark(context);
    final headerBg =
        isDark ? AppColors.surfaceVariantDark : AppColors.textPrimaryLight;
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return Container(
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () =>
              context.push('/user/tournaments/${tournament.tournamentId}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: headerBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.card),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadii.tag),
                          ),
                          child: Text(
                            AppFormatters.toTitleCase(tournament.sportType),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor(context),
                            borderRadius: BorderRadius.circular(AppRadii.tag),
                          ),
                          child: Text(
                            tournament.status.label,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Gap(16),
                    Text(
                      tournament.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimaryDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Gap(4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 14, color: AppColors.textSecondaryDark),
                        const Gap(4),
                        Expanded(
                          child: Text(
                            tournament.turfName ?? 'Multiple venues',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondaryDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _DetailMetric(
                          icon: Icons.calendar_today_outlined,
                          title: 'Starts',
                          value: _formatDate(tournament.startDate),
                        ),
                        _DetailMetric(
                          icon: Icons.groups_outlined,
                          title: 'Spots left',
                          value: isUpcoming
                              ? '$spotsLeft / ${tournament.maxTeams}'
                              : 'Closed',
                        ),
                        _DetailMetric(
                          icon: Icons.payments_outlined,
                          title: 'Entry fee',
                          value: tournament.entryFee == 0
                              ? 'Free'
                              : AppFormatters.formatCurrency(
                                  tournament.entryFee),
                          valueColor: tournament.entryFee == 0
                              ? AppColors.positive(context)
                              : null,
                        ),
                      ],
                    ),
                    if (tournament.prizePool != null &&
                        tournament.prizePool! > 0) ...[
                      const Gap(16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.08),
                          borderRadius:
                              BorderRadius.circular(AppRadii.control),
                          border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.military_tech_outlined,
                                size: 18, color: AppColors.warning),
                            const Gap(8),
                            Text(
                              'Prize pool: ',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.inkSecondary(context),
                              ),
                            ),
                            Text(
                              AppFormatters.formatCurrency(
                                  tournament.prizePool!),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFeatures: kTabularNums,
                                color: AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat('MMM d, yyyy').format(dt);
    } catch (_) {
      return dateStr.isNotEmpty ? dateStr : 'TBA';
    }
  }
}

class _DetailMetric extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color? valueColor;

  const _DetailMetric({
    required this.icon,
    required this.title,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.inkMuted(context)),
            const Gap(4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.inkSecondary(context),
              ),
            ),
          ],
        ),
        const Gap(4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            fontFeatures: kTabularNums,
            color: valueColor ?? AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}
