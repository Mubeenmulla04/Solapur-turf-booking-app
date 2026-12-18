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

class TeamDetailScreen extends ConsumerWidget {
  final String teamId;
  const TeamDetailScreen({super.key, required this.teamId});

  void _copyInviteCode(BuildContext context, Team team) {
    HapticFeedback.lightImpact();
    if (team.teamCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Invite code is visible to squad members only.')),
      );
      return;
    }
    Clipboard.setData(ClipboardData(text: team.teamCode));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Team code ${team.teamCode} copied'),
        backgroundColor: AppColors.positive(context),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showSquadStatsDialog(BuildContext context, Team team) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${team.teamName} Overview'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _statRow(ctx, 'Sport', AppFormatters.toTitleCase(team.sportType)),
            const Gap(8),
            _statRow(
                ctx,
                'Home city',
                team.homeCity?.isNotEmpty == true
                    ? team.homeCity!
                    : 'Not set'),
            const Gap(8),
            _statRow(ctx, 'Squad roster', '${team.memberCount} players'),
            const Gap(8),
            _statRow(
              ctx,
              'Join code status',
              team.teamCode.isNotEmpty
                  ? 'Active (${team.teamCode})'
                  : 'Members only',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _statRow(BuildContext context, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: AppColors.inkSecondary(context))),
        const Gap(12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontFeatures: kTabularNums,
              color: AppColors.inkPrimary(context),
            ),
          ),
        ),
      ],
    );
  }

  void _showInviteDialog(BuildContext context, Team team) {
    if (team.teamCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Only squad members can view and share the invite code.'),
        ),
      );
      return;
    }
    final accent = AppColors.accent(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Invite players'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Share this 8-character squad code with teammates so they can join:',
            ),
            const Gap(16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.accentSoft(ctx),
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: SelectableText(
                team.teamCode,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  fontFeatures: kTabularNums,
                  fontFamily: 'monospace',
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: team.teamCode));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Invite code ${team.teamCode} copied'),
                  backgroundColor: AppColors.positive(context),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Code'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLeaveTeam(
      BuildContext context, WidgetRef ref, Team team) async {
    final neg = AppColors.negative(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave squad?'),
        content: Text('Leave "${team.teamName}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Leave', style: TextStyle(color: neg)),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    final ok =
        await ref.read(teamMutationProvider.notifier).leaveTeam(team.teamId);
    if (!context.mounted) return;
    if (ok) {
      ref.invalidate(myTeamsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Left squad'),
          backgroundColor: AppColors.positive(context),
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/user/teams');
      }
    } else {
      final err = ref.read(teamMutationProvider).error?.toString() ??
          'Could not leave squad';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: neg),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamAsync = ref.watch(teamDetailProvider(teamId));
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final neg = AppColors.negative(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: const Text('Squad details'),
          actions: [
            if (teamAsync.valueOrNull != null)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  final team = teamAsync.valueOrNull!;
                  if (value == 'copy') {
                    _copyInviteCode(context, team);
                  } else if (value == 'leave') {
                    _confirmLeaveTeam(context, ref, team);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'copy', child: Text('Copy invite code')),
                  PopupMenuItem(
                    value: 'leave',
                    child: Text('Leave squad', style: TextStyle(color: neg)),
                  ),
                ],
              ),
          ],
        ),
        body: teamAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(teamDetailProvider(teamId)),
          ),
          data: (team) => Stack(
            children: [
              SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context),
                        borderRadius: BorderRadius.circular(AppRadii.panel),
                        border: Border.all(color: accent.withValues(alpha: 0.25)),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        team.teamName.isNotEmpty
                            ? team.teamName[0].toUpperCase()
                            : 'T',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w500,
                          color: accent,
                        ),
                      ),
                    ),
                    const Gap(16),
                    Text(
                      team.teamName,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                        color: inkPrimary,
                      ),
                    ),
                    const Gap(4),
                    Text(
                      AppFormatters.toTitleCase(team.sportType),
                      style: TextStyle(
                        fontSize: 14,
                        color: inkSecondary,
                      ),
                    ),
                    const Gap(24),

                    Row(
                      children: [
                        Expanded(
                          child: _TeamActionCard(
                            icon: Icons.qr_code_rounded,
                            label: team.teamCode.isNotEmpty
                                ? 'Share Join Code'
                                : 'Members Only',
                            onTap: () => _copyInviteCode(context, team),
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: _TeamActionCard(
                            icon: Icons.emoji_events_outlined,
                            label: 'View Stats',
                            onTap: () {
                              HapticFeedback.lightImpact();
                              _showSquadStatsDialog(context, team);
                            },
                          ),
                        ),
                      ],
                    ),

                    const Gap(28),

                    if (team.description?.isNotEmpty == true ||
                        (team.homeCity != null &&
                            team.homeCity!.isNotEmpty)) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'About the club',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                      ),
                      const Gap(12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: hairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (team.homeCity != null &&
                                team.homeCity!.isNotEmpty) ...[
                              Row(
                                children: [
                                  Icon(Icons.location_city_outlined,
                                      size: 16, color: inkSecondary),
                                  const Gap(8),
                                  Text(
                                    'Based in ${team.homeCity}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              if (team.description?.isNotEmpty == true)
                                const Gap(12),
                            ],
                            if (team.description?.isNotEmpty == true)
                              Text(
                                team.description!,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: inkSecondary,
                                  height: 1.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Gap(28),
                    ],

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Roster',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                        Text(
                          '${team.memberCount} players',
                          style: TextStyle(
                            fontSize: 13,
                            fontFeatures: kTabularNums,
                            color: inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const Gap(12),

                    if (team.members != null)
                      Container(
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: hairline),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: team.members!.length,
                          separatorBuilder: (_, __) => Divider(
                              height: 1, indent: 68, color: hairline),
                          itemBuilder: (context, index) {
                            final member = team.members![index];
                            final isAdmin = member.role == TeamMemberRole.admin;

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: isAdmin
                                        ? AppColors.accentSoft(context)
                                        : AppColors.raised(context),
                                    child: Text(
                                      member.fullName.isNotEmpty
                                          ? member.fullName[0].toUpperCase()
                                          : 'P',
                                      style: TextStyle(
                                        color: isAdmin ? accent : inkSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const Gap(12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          member.fullName,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: inkPrimary,
                                          ),
                                        ),
                                        const Gap(2),
                                        Text(
                                          member.email,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isAdmin)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentSoft(context),
                                        borderRadius:
                                            BorderRadius.circular(AppRadii.tag),
                                      ),
                                      child: Text(
                                        'Captain',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),

                    const Gap(112),
                  ],
                ),
              ),

              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  decoration: BoxDecoration(
                    color: cardSurface,
                    border: Border(top: BorderSide(color: hairline)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        _showInviteDialog(context, team);
                      },
                      icon: const Icon(Icons.person_add_outlined, size: 18),
                      label: const Text('Invite Player'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TeamActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.card),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.raised(context),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(icon, color: AppColors.accent(context), size: 18),
            ),
            const Gap(8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
