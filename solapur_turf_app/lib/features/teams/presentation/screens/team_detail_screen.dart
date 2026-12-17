import 'dart:ui';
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
        const SnackBar(content: Text('Invite code is visible to squad members only.')),
      );
      return;
    }
    Clipboard.setData(ClipboardData(text: team.teamCode));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Team Code ${team.teamCode} copied to clipboard!'),
        backgroundColor: AppColors.success,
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
            _statRow('Sport', AppFormatters.toTitleCase(team.sportType)),
            const Gap(8),
            _statRow('Home City', team.homeCity?.isNotEmpty == true ? team.homeCity! : 'Not set'),
            const Gap(8),
            _statRow('Squad Roster', '${team.memberCount} players'),
            const Gap(8),
            _statRow('Join Code Status', team.teamCode.isNotEmpty ? 'Active (${team.teamCode})' : 'Members only'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondaryLight)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }

  void _showInviteDialog(BuildContext context, Team team) {
    if (team.teamCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only squad members can view and share the invite code.')),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Invite Players'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Share this 8-character squad code with teammates so they can join:'),
            const Gap(16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: SelectableText(
                team.teamCode,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: team.teamCode));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Invite code ${team.teamCode} copied!'),
                  backgroundColor: AppColors.success,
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

  Future<void> _confirmLeaveTeam(BuildContext context, WidgetRef ref, Team team) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Squad?'),
        content: Text('Are you sure you want to leave "${team.teamName}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    final ok = await ref.read(teamMutationProvider.notifier).leaveTeam(team.teamId);
    if (!context.mounted) return;
    if (ok) {
      ref.invalidate(myTeamsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Left squad'), backgroundColor: AppColors.success),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/user/teams');
      }
    } else {
      final err = ref.read(teamMutationProvider).error?.toString() ?? 'Could not leave squad';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamAsync = ref.watch(teamDetailProvider(teamId));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.backgroundLight,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: AppColors.backgroundLight,
          iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
          actions: [
            if (teamAsync.valueOrNull != null)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) {
                  final team = teamAsync.valueOrNull!;
                  if (value == 'copy') {
                    _copyInviteCode(context, team);
                  } else if (value == 'leave') {
                    _confirmLeaveTeam(context, ref, team);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'copy', child: Text('Copy Invite Code')),
                  PopupMenuItem(value: 'leave', child: Text('Leave Squad', style: TextStyle(color: AppColors.error))),
                ],
              ),
          ],
        ),
        body: teamAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => AppErrorWidget(
            message: e is Failure ? e.userMessage : e.toString(),
            onRetry: () => ref.invalidate(teamDetailProvider(teamId)),
          ),
          data: (team) => Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // ── Team Crest & Main Info ──
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.2), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        )
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      team.teamName.isNotEmpty ? team.teamName[0].toUpperCase() : 'T',
                      style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const Gap(24),
                  Text(
                    team.teamName,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                      color: AppColors.textPrimaryLight,
                    ),
                  ),
                  const Gap(8),
                  Text(
                    AppFormatters.toTitleCase(team.sportType),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondaryLight,
                      letterSpacing: 2,
                    ),
                  ),
                  const Gap(24),

                  // ── Action Grid ──
                  Row(
                    children: [
                      Expanded(
                        child: _TeamActionCard(
                          icon: Icons.qr_code_rounded,
                          label: team.teamCode.isNotEmpty ? 'Share Join Code' : 'Members Only',
                          color: AppColors.textPrimaryLight,
                          onTap: () => _copyInviteCode(context, team),
                        ),
                      ),
                      const Gap(16),
                      Expanded(
                        child: _TeamActionCard(
                          icon: Icons.emoji_events_rounded,
                          label: 'View Stats',
                          color: AppColors.primaryDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _showSquadStatsDialog(context, team);
                          },
                        ),
                      ),
                    ],
                  ),
                  
                  const Gap(32),

                  // ── Description Box ──
                  if (team.description?.isNotEmpty == true || (team.homeCity != null && team.homeCity!.isNotEmpty)) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: const Text('About the Club', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    const Gap(12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.dividerLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (team.homeCity != null && team.homeCity!.isNotEmpty) ...[
                            Row(
                              children: [
                                const Icon(Icons.location_city, size: 16, color: AppColors.textSecondaryLight),
                                const Gap(8),
                                Text(
                                  'Based in ${team.homeCity}',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimaryLight),
                                ),
                              ],
                            ),
                            if (team.description?.isNotEmpty == true) const Gap(16),
                          ],
                          if (team.description?.isNotEmpty == true)
                            Text(
                              team.description!,
                              style: const TextStyle(fontSize: 14, color: AppColors.textSecondaryLight, height: 1.5),
                            ),
                        ],
                      ),
                    ),
                    const Gap(32),
                  ],

                  // ── Team Roster ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Roster', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariantLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${team.memberCount} Mates',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondaryLight),
                        ),
                      ),
                    ],
                  ),
                  const Gap(16),
                  
                  if (team.members != null)
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.dividerLight),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: team.members!.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, indent: 70, color: AppColors.dividerLight),
                        itemBuilder: (context, index) {
                          final member = team.members![index];
                          final isAdmin = member.role == TeamMemberRole.admin;
                          
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: isAdmin ? AppColors.primaryContainer : AppColors.surfaceVariantLight,
                                  child: Text(
                                    member.fullName.isNotEmpty ? member.fullName[0].toUpperCase() : 'P',
                                    style: TextStyle(
                                      color: isAdmin ? AppColors.primary : AppColors.textSecondaryLight,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const Gap(16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        member.fullName,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimaryLight,
                                        ),
                                      ),
                                      const Gap(2),
                                      Text(
                                        member.email,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondaryLight,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isAdmin)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryContainer.withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                                    ),
                                    child: const Text('CAPTAIN', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.primaryDark, letterSpacing: 1.1)),
                                  )
                                else
                                  const Icon(Icons.more_horiz, color: AppColors.textHint, size: 20),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    
                  const Gap(120), // Padding for Add Member Button
                ],
              ),
            ),
            
            // ── Sticky Floating Action Bar ──
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight.withValues(alpha: 0.85),
                      border: const Border(top: BorderSide(color: AppColors.dividerLight, width: 0.5)),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        _showInviteDialog(context, team);
                      },
                      icon: const Icon(Icons.person_add_rounded, color: Colors.white),
                      label: const Text('Invite Player', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: AppColors.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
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
  final Color color;
  final VoidCallback onTap;

  const _TeamActionCard({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.dividerLight),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadowLight.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.backgroundLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const Gap(12),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
