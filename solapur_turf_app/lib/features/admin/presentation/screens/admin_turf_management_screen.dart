import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../turf/presentation/providers/turf_provider.dart';
import 'admin_dashboard_screen.dart';

final _adminTurfsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/admin/turfs');
    final list = res.data is Map ? (res.data['data'] as List?) ?? [] : [];
    return List<Map<String, dynamic>>.from(list);
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class AdminTurfManagementScreen extends ConsumerWidget {
  const AdminTurfManagementScreen({super.key});

  Future<void> _setVerified(
    BuildContext context,
    WidgetRef ref,
    String turfId,
    bool verify,
  ) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.put(
        '/admin/turfs/$turfId/verify',
        queryParameters: {'isVerified': verify},
      );
      ref.invalidate(_adminTurfsProvider);
      ref.invalidate(adminStatsProvider);
      ref.invalidate(turfsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            verify ? 'Turf verified and published' : 'Turf verification revoked',
          ),
          backgroundColor:
              verify ? AppColors.positive(context) : AppColors.warning,
        ),
      );
    } on DioException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: ${AppException.fromDioException(e).message}'),
          backgroundColor: AppColors.negative(context),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turfsAsync = ref.watch(_adminTurfsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: Text(
            'Turf Management',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 18,
              color: AppColors.inkPrimary(context),
            ),
          ),
          backgroundColor: AppColors.canvas(context),
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: AppColors.inkPrimary(context)),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: AppColors.hairline(context)),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh turfs',
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: () => ref.invalidate(_adminTurfsProvider),
            ),
          ],
        ),
        body: turfsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: AppColors.accent(context)),
          ),
          error: (e, _) => AppErrorWidget(
            message: 'Failed to load turfs: $e',
            onRetry: () => ref.invalidate(_adminTurfsProvider),
          ),
          data: (turfs) => RefreshIndicator(
            color: AppColors.accent(context),
            onRefresh: () async => ref.invalidate(_adminTurfsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: turfs.length,
              separatorBuilder: (_, __) => const Gap(12),
              itemBuilder: (context, i) {
                final t = turfs[i];
                final turfId = (t['turfId'] ?? t['id'] ?? '').toString();
                final isActive = t['isActive'] ?? t['active'] ?? false;
                final isVerified = t['isVerified'] ?? t['verified'] ?? false;
                final isFeatured = t['isFeatured'] ?? t['featured'] ?? false;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: AppColors.hairline(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t['turfName']?.toString() ?? 'Turf',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 15,
                                    color: AppColors.inkPrimary(context),
                                  ),
                                ),
                                const Gap(4),
                                Text(
                                  '${t['city'] ?? 'Solapur'} • ${t['sportType'] ?? ''}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.inkSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              isFeatured
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: isFeatured
                                  ? AppColors.warning
                                  : AppColors.inkMuted(context),
                              size: 20,
                            ),
                            tooltip: isFeatured
                                ? 'Remove featured'
                                : 'Mark as featured',
                            onPressed: () async {
                              try {
                                final dio = ref.read(apiClientProvider);
                                await dio.put(
                                  '/admin/turfs/$turfId/featured',
                                  queryParameters: {'isFeatured': !isFeatured},
                                );
                                ref.invalidate(_adminTurfsProvider);
                                ref.invalidate(adminStatsProvider);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      !isFeatured
                                          ? 'Turf marked as featured'
                                          : 'Turf removed from featured',
                                    ),
                                  ),
                                );
                              } catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed: $e'),
                                    backgroundColor:
                                        AppColors.negative(context),
                                  ),
                                );
                              }
                            },
                          ),
                          Switch(
                            value: isActive,
                            activeTrackColor: AppColors.accent(context),
                            onChanged: (val) async {
                              try {
                                final dio = ref.read(apiClientProvider);
                                await dio.put(
                                  '/admin/turfs/$turfId/status',
                                  queryParameters: {'isActive': val},
                                );
                                ref.invalidate(_adminTurfsProvider);
                                ref.invalidate(adminStatsProvider);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Turf ${val ? 'enabled' : 'disabled'}',
                                    ),
                                  ),
                                );
                              } catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to update status: $e'),
                                    backgroundColor:
                                        AppColors.negative(context),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const Gap(12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: StatusChip(
                              label: isVerified
                                  ? 'Verified'
                                  : 'Pending verification',
                              color: isVerified
                                  ? AppColors.positive(context)
                                  : AppColors.warning,
                            ),
                          ),
                          const Gap(12),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _setVerified(context, ref, turfId, !isVerified),
                            icon: Icon(
                              isVerified
                                  ? Icons.gpp_bad_outlined
                                  : Icons.verified_outlined,
                              size: 16,
                            ),
                            label: Text(isVerified ? 'Revoke' : 'Verify turf'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              foregroundColor: isVerified
                                  ? AppColors.negative(context)
                                  : AppColors.accent(context),
                              side: BorderSide(
                                color: isVerified
                                    ? AppColors.negative(context)
                                    : AppColors.accent(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadii.control),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
