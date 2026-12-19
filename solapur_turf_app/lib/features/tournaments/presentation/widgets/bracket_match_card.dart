import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/tournament.dart';

class BracketMatchCard extends StatelessWidget {
  final TournamentMatch match;
  final VoidCallback? onTap;

  const BracketMatchCard({
    super.key,
    required this.match,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLive = match.status == TournamentMatchStatus.live;
    final bool isCompleted = match.status == TournamentMatchStatus.completed;
    final accent = AppColors.accent(context);
    final neg = AppColors.negative(context);
    final hairline = AppColors.hairline(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 200,
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: isLive ? accent : hairline,
            width: isLive ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Match #${match.matchNumber}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    fontFeatures: kTabularNums,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                if (isLive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: neg.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Live',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: neg,
                      ),
                    ),
                  ),
              ],
            ),
            const Gap(8),
            _buildTeamRow(
              context,
              match.teamA?.teamName ?? 'TBD',
              match.scoreA,
              match.winnerId == match.teamA?.teamId && isCompleted,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Divider(height: 1, thickness: 1, color: hairline),
            ),
            _buildTeamRow(
              context,
              match.teamB?.teamName ?? 'TBD',
              match.scoreB,
              match.winnerId == match.teamB?.teamId && isCompleted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamRow(
      BuildContext context, String name, int? score, bool isWinner) {
    final accent = AppColors.accent(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isWinner ? FontWeight.w600 : FontWeight.w400,
              color: isWinner ? accent : AppColors.inkPrimary(context),
            ),
          ),
        ),
        const Gap(8),
        Text(
          score?.toString() ?? '-',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFeatures: kTabularNums,
            color: isWinner ? accent : AppColors.inkSecondary(context),
          ),
        ),
      ],
    );
  }
}
