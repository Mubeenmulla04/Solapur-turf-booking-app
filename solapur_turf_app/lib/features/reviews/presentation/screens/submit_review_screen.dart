import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/review_provider.dart';

class SubmitReviewScreen extends ConsumerStatefulWidget {
  final String turfId;
  final String turfName;

  const SubmitReviewScreen({
    super.key,
    required this.turfId,
    required this.turfName,
  });

  @override
  ConsumerState<SubmitReviewScreen> createState() => _SubmitReviewScreenState();
}

class _SubmitReviewScreenState extends ConsumerState<SubmitReviewScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _commentCtrl = TextEditingController();
  int _rating = 0;
  int _hoveredRating = 0;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: AppMotion.enter,
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: AppMotion.curve,
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a star rating'),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.mediumImpact();
    await ref.read(reviewNotifierProvider.notifier).submitReview(
          turfId: widget.turfId,
          rating: _rating,
          comment: _commentCtrl.text.trim(),
        );

    if (!mounted) return;
    final state = ref.read(reviewNotifierProvider);
    state.when(
      data: (_) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Review submitted'),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      },
      error: (e, _) {
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      loading: () {},
    );
  }

  String _getRatingLabel(int rating) => switch (rating) {
        1 => 'Poor',
        2 => 'Below average',
        3 => 'Average',
        4 => 'Good',
        5 => 'Excellent',
        _ => 'Tap a star to rate',
      };

  @override
  Widget build(BuildContext context) {
    final reviewState = ref.watch(reviewNotifierProvider);
    final isLoading = reviewState.isLoading;
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(title: const Text('Write a review')),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: AppColors.hairline(context)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft(context),
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                          ),
                          child: Icon(Icons.sports_soccer_rounded,
                              color: accent, size: 22),
                        ),
                        const Gap(16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Venue played',
                                style:
                                    TextStyle(fontSize: 12, color: inkSecondary),
                              ),
                              const Gap(4),
                              Text(
                                widget.turfName,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w500,
                                  color: inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(32),
                  Text(
                    'Rating',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: inkPrimary,
                    ),
                  ),
                  const Gap(16),
                  Center(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (index) {
                            final starIndex = index + 1;
                            final filled = starIndex <=
                                (_hoveredRating > 0 ? _hoveredRating : _rating);
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _rating = starIndex);
                              },
                              onTapDown: (_) =>
                                  setState(() => _hoveredRating = starIndex),
                              onTapUp: (_) =>
                                  setState(() => _hoveredRating = 0),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Icon(
                                  filled
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 40,
                                  color: filled ? AppColors.warning : inkMuted,
                                ),
                              ),
                            );
                          }),
                        ),
                        const Gap(12),
                        Text(
                          _getRatingLabel(
                              _hoveredRating > 0 ? _hoveredRating : _rating),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: _rating > 0
                                ? (_rating >= 4
                                    ? AppColors.positive(context)
                                    : AppColors.warning)
                                : inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(32),
                  Text(
                    'Review details',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: inkPrimary,
                    ),
                  ),
                  const Gap(12),
                  AppTextField(
                    label: 'Your review',
                    hint: 'Describe the pitch surface, lighting, and facilities',
                    controller: _commentCtrl,
                    maxLines: 5,
                    enabled: !isLoading,
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final trimmed = v?.trim() ?? '';
                      if (trimmed.isEmpty) return 'Review is required';
                      if (trimmed.length < 10) {
                        return 'Review must be at least 10 characters';
                      }
                      if (trimmed.length > 1000) {
                        return 'Review cannot exceed 1000 characters';
                      }
                      return null;
                    },
                  ),
                  const Gap(8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${_commentCtrl.text.length} characters',
                      style: TextStyle(
                        fontSize: 12,
                        fontFeatures: kTabularNums,
                        color: inkMuted,
                      ),
                    ),
                  ),
                  const Gap(32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : _submit,
                      child: isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Submit Review'),
                    ),
                  ),
                  const Gap(16),
                  Text(
                    'Reviews are verified against completed bookings.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
