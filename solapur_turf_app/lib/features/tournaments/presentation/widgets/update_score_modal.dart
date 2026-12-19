import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/tournament.dart';
import '../providers/tournament_matches_provider.dart';

class UpdateScoreModal extends ConsumerStatefulWidget {
  final String tournamentId;
  final TournamentMatch match;

  const UpdateScoreModal({
    super.key,
    required this.tournamentId,
    required this.match,
  });

  @override
  ConsumerState<UpdateScoreModal> createState() => _UpdateScoreModalState();
}

class _UpdateScoreModalState extends ConsumerState<UpdateScoreModal> {
  late final TextEditingController _scoreAController;
  late final TextEditingController _scoreBController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _scoreAController =
        TextEditingController(text: (widget.match.scoreA ?? 0).toString());
    _scoreBController =
        TextEditingController(text: (widget.match.scoreB ?? 0).toString());
  }

  @override
  void dispose() {
    _scoreAController.dispose();
    _scoreBController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final sA = int.tryParse(_scoreAController.text);
    final sB = int.tryParse(_scoreBController.text);

    if (sA == null || sB == null) return;
    if (sA == sB) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Knockout matches cannot end in a draw')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final success = await ref
          .read(matchScoreProvider(widget.tournamentId).notifier)
          .updateScore(matchId: widget.match.matchId, scoreA: sA, scoreB: sB);
      if (success && mounted) {
        ref.invalidate(tournamentMatchesProvider(widget.tournamentId));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 24,
        right: 24,
      ),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Enter match result',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(context),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const Gap(20),
          Row(
            children: [
              Expanded(
                child: _ScoreInput(
                  teamName: widget.match.teamA?.teamName ?? 'TBD',
                  controller: _scoreAController,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'vs',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
              ),
              Expanded(
                child: _ScoreInput(
                  teamName: widget.match.teamB?.teamName ?? 'TBD',
                  controller: _scoreBController,
                ),
              ),
            ],
          ),
          const Gap(24),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            child: _isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  )
                : const Text('Confirm Result'),
          ),
        ],
      ),
    );
  }
}

class _ScoreInput extends StatelessWidget {
  final String teamName;
  final TextEditingController controller;

  const _ScoreInput({required this.teamName, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          teamName,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: AppColors.inkPrimary(context),
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const Gap(8),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w500,
            fontFeatures: kTabularNums,
            color: AppColors.inkPrimary(context),
          ),
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ],
    );
  }
}
