import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../turf/data/models/turf_model.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import 'owner_create_turf_screen.dart';
import 'owner_dashboard_screen.dart';
import 'owner_dynamic_pricing_screen.dart';

final myTurfsProvider =
    FutureProvider.autoDispose<List<TurfListing>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  final res = await dio.get('/turfs/owner/my-turfs');
  final list = res.data['data'] as List;
  return list.map((e) => TurfListingModel.fromJson(e).toDomain()).toList();
});

class OwnerManageTurfsScreen extends ConsumerWidget {
  const OwnerManageTurfsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turfsAsync = ref.watch(myTurfsProvider);
    final accent = AppColors.accent(context);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: const Text('Manage my turfs'),
        actions: [
          IconButton(
            icon: Icon(Icons.add_rounded, color: accent),
            onPressed: () => context.push('/owner/turfs/create'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myTurfsProvider),
        color: accent,
        child: turfsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
          ),
          error: (err, _) => Center(child: Text('Failed to load: $err')),
          data: (turfs) {
            if (turfs.isEmpty) {
              return EmptyStateWidget(
                icon: Icons.stadium_outlined,
                title: 'No turfs listed',
                subtitle: 'Register a turf to start accepting bookings.',
                actionLabel: 'List New Turf',
                onAction: () => context.push('/owner/turfs/create'),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: turfs.length,
              separatorBuilder: (_, __) => const Gap(12),
              itemBuilder: (context, i) => _ManageTurfCard(turf: turfs[i]),
            );
          },
        ),
      ),
    );
  }
}

class _ManageTurfCard extends ConsumerWidget {
  final TurfListing turf;
  const _ManageTurfCard({required this.turf});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hairline = AppColors.hairline(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final pos = AppColors.positive(context);
    final neg = AppColors.negative(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: hairline),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context),
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  image: turf.imageUrls != null && turf.imageUrls!.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(turf.imageUrls!.first),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: turf.imageUrls == null || turf.imageUrls!.isEmpty
                    ? Icon(Icons.stadium_outlined, color: accent)
                    : null,
              ),
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      turf.turfName,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 16,
                        color: inkPrimary,
                      ),
                    ),
                    const Gap(4),
                    Text(
                      '${turf.city}, ${turf.state}',
                      style: TextStyle(color: inkSecondary, fontSize: 13),
                    ),
                    const Gap(4),
                    Text(
                      turf.isActive ? 'Active' : 'Inactive',
                      style: TextStyle(
                        color: turf.isActive ? pos : neg,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(16),
          Divider(height: 1, color: hairline),
          const Gap(8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OwnerCreateTurfScreen(editTurf: turf),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
              ),
              Container(width: 1, height: 20, color: hairline),
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          OwnerDynamicPricingScreen(turfId: turf.turfId),
                    ),
                  );
                },
                icon: const Icon(Icons.trending_up_rounded,
                    size: 16, color: AppColors.warning),
                label: const Text('Pricing',
                    style: TextStyle(color: AppColors.warning)),
              ),
              Container(width: 1, height: 20, color: hairline),
              TextButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Delete turf?'),
                      content:
                          const Text('This listing will be permanently removed.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: Text('Delete', style: TextStyle(color: neg)),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    try {
                      await ref
                          .read(apiClientProvider)
                          .delete('/turfs/${turf.turfId}');
                      ref.invalidate(myTurfsProvider);
                      ref.invalidate(ownerStatsProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Turf deleted')),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e')),
                        );
                      }
                    }
                  }
                },
                icon: Icon(Icons.delete_outline_rounded, size: 16, color: neg),
                label: Text('Delete', style: TextStyle(color: neg)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
