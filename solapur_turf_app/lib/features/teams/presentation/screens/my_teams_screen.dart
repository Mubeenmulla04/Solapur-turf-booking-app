import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/team.dart';
import '../providers/team_provider.dart';

class MyTeamsScreen extends ConsumerWidget {
  const MyTeamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamsAsync = ref.watch(myTeamsProvider);
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: const Text('My squads'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: hairline),
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.group_add_outlined, size: 18, color: accent),
                  tooltip: 'Join team',
                  onPressed: () => context.push('/user/teams/join'),
                ),
              ),
            ),
          ],
        ),
        body: teamsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(myTeamsProvider),
          ),
          data: (teams) => teams.isEmpty
              ? EmptyStateWidget(
                  icon: Icons.groups_outlined,
                  title: 'No squads yet',
                  subtitle: 'Create a squad or join an existing team with a code.',
                  actionLabel: 'Create Squad',
                  onAction: () => context.push('/user/teams/create'),
                )
              : RefreshIndicator(
                  onRefresh: () async => ref.invalidate(myTeamsProvider),
                  color: accent,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                    itemCount: teams.length,
                    separatorBuilder: (_, __) => const Gap(12),
                    itemBuilder: (_, i) => _TeamCard(team: teams[i]),
                  ),
                ),
        ),
        floatingActionButton: teamsAsync.maybeWhen(
          data: (teams) => teams.isNotEmpty
              ? FloatingActionButton.extended(
                  onPressed: () => context.push('/user/teams/create'),
                  label: const Text('Create'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  backgroundColor: accent,
                  foregroundColor: AppColors.isDark(context)
                      ? AppColors.backgroundDark
                      : Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                )
              : null,
          orElse: () => null,
        ),
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  final Team team;
  const _TeamCard({required this.team});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () {
            HapticFeedback.lightImpact();
            context.push('/user/teams/${team.teamId}');
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: accent.withValues(alpha: 0.2)),
                  ),
                  child: Center(
                    child: Text(
                      team.teamName.isNotEmpty
                          ? team.teamName[0].toUpperCase()
                          : 'T',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                const Gap(16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              team.teamName,
                              style: TextStyle(
                                fontSize: 16,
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
                              color: AppColors.raised(context),
                              borderRadius: BorderRadius.circular(AppRadii.tag),
                              border: Border.all(color: hairline),
                            ),
                            child: Text(
                              team.teamCode,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                fontFeatures: kTabularNums,
                                color: inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Gap(4),
                      Text(
                        AppFormatters.toTitleCase(team.sportType),
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                      const Gap(8),
                      Row(
                        children: [
                          Icon(Icons.people_outline_rounded,
                              size: 14, color: inkMuted),
                          const Gap(4),
                          Text(
                            '${team.memberCount} players',
                            style: TextStyle(
                              fontSize: 12,
                              fontFeatures: kTabularNums,
                              color: inkSecondary,
                            ),
                          ),
                          if (team.homeCity != null &&
                              team.homeCity!.isNotEmpty) ...[
                            const Gap(12),
                            Icon(Icons.location_city_outlined,
                                size: 14, color: inkMuted),
                            const Gap(4),
                            Flexible(
                              child: Text(
                                team.homeCity!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: inkSecondary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
