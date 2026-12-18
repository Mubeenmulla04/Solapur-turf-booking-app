import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/review_provider.dart';

class ReviewListWidget extends ConsumerWidget {
  final String turfId;
  final String turfName;
  const ReviewListWidget({
    super.key,
    required this.turfId,
    this.turfName = 'Turf',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(turfReviewsProvider(turfId));
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Ratings and reviews',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: inkPrimary,
              ),
            ),
            TextButton.icon(
              onPressed: () => context.push(
                '/user/reviews/submit/$turfId',
                extra: {'turfName': turfName},
              ),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Write review'),
            ),
          ],
        ),
        const Gap(12),
        reviewsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (reviews) {
            if (reviews.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: hairline),
                ),
                child: Column(
                  children: [
                    Icon(Icons.rate_review_outlined, size: 32, color: inkMuted),
                    const Gap(12),
                    Text(
                      'No reviews yet',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: inkPrimary,
                      ),
                    ),
                    const Gap(4),
                    Text(
                      'Completed bookings can leave a review for this turf.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: inkSecondary, fontSize: 13),
                    ),
                  ],
                ),
              );
            }
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reviews.length,
              separatorBuilder: (_, __) => const Gap(12),
              itemBuilder: (context, i) {
                final r = reviews[i];
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardSurface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            r.userName,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: inkPrimary,
                            ),
                          ),
                          Row(
                            children: List.generate(5, (index) {
                              return Icon(
                                index < r.rating
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: index < r.rating
                                    ? AppColors.warning
                                    : inkMuted,
                                size: 16,
                              );
                            }),
                          ),
                        ],
                      ),
                      if (r.isVerifiedReview) ...[
                        const Gap(4),
                        Row(
                          children: [
                            Icon(Icons.verified_outlined,
                                color: accent, size: 12),
                            const Gap(4),
                            Text(
                              'Verified booking',
                              style: TextStyle(
                                fontSize: 12,
                                color: accent,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Gap(12),
                      Text(
                        r.comment,
                        style: TextStyle(
                          color: inkSecondary,
                          height: 1.45,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class SubmitReviewSheet extends ConsumerStatefulWidget {
  final String turfId;
  const SubmitReviewSheet({super.key, required this.turfId});

  @override
  ConsumerState<SubmitReviewSheet> createState() => _SubmitReviewSheetState();
}

class _SubmitReviewSheetState extends ConsumerState<SubmitReviewSheet> {
  int _rating = 5;
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reviewNotifierProvider);
    final isLoading = state.isLoading;

    ref.listen(reviewNotifierProvider, (_, next) {
      next.whenOrNull(
        data: (_) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Review submitted'),
              backgroundColor: AppColors.positive(context),
            ),
          );
        },
        error: (e, _) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.negative(context),
          ),
        ),
      );
    });

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: AppColors.canvas(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.panel),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.hairline(context),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const Gap(20),
            Text(
              'Rate your match',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(context),
              ),
            ),
            const Gap(8),
            Text(
              'How was the turf condition and facility?',
              style: TextStyle(color: AppColors.inkSecondary(context)),
            ),
            const Gap(24),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (i) {
                  final starVal = i + 1;
                  return IconButton(
                    iconSize: 36,
                    onPressed: () => setState(() => _rating = starVal),
                    icon: Icon(
                      starVal <= _rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: starVal <= _rating
                          ? AppColors.warning
                          : AppColors.inkMuted(context),
                    ),
                  );
                }),
              ),
            ),
            const Gap(24),
            TextField(
              controller: _commentController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Share details on pitch quality and amenities',
              ),
            ),
            const Gap(24),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () {
                      ref.read(reviewNotifierProvider.notifier).submitReview(
                            turfId: widget.turfId,
                            rating: _rating,
                            comment: _commentController.text,
                          );
                    },
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Post Review'),
            ),
          ],
        ),
      ),
    );
  }
}
