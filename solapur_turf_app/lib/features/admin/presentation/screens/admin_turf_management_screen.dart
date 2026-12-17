import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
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
      await dio.put('/admin/turfs/$turfId/verify', queryParameters: {'isVerified': verify});
      ref.invalidate(_adminTurfsProvider);
      ref.invalidate(adminStatsProvider);
      ref.invalidate(turfsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(verify ? 'Turf verified & published!' : 'Turf verification revoked'),
          backgroundColor: verify ? AppColors.success : AppColors.warning,
        ),
      );
    } on DioException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: ${AppException.fromDioException(e).message}'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turfsAsync = ref.watch(_adminTurfsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.backgroundLight,
        appBar: AppBar(
          title: const Text(
            'Turf Management',
            style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
          ),
          backgroundColor: AppColors.backgroundLight,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => ref.invalidate(_adminTurfsProvider),
            ),
          ],
        ),
        body: turfsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (e, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Error: $e'),
                const Gap(8),
                ElevatedButton(
                  onPressed: () => ref.invalidate(_adminTurfsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          data: (turfs) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(_adminTurfsProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: turfs.length,
              itemBuilder: (context, i) {
                final t = turfs[i];
                final turfId = (t['turfId'] ?? t['id'] ?? '').toString();
                final isActive = t['isActive'] ?? t['active'] ?? false;
                final isVerified = t['isVerified'] ?? t['verified'] ?? false;
                final isFeatured = t['isFeatured'] ?? t['featured'] ?? false;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  const Gap(2),
                                  Text(
                                    '${t['city'] ?? ''}, ${t['sportType'] ?? ''}',
                                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                isFeatured ? Icons.star_rounded : Icons.star_border_rounded,
                                color: isFeatured ? const Color(0xFFFFB300) : AppColors.textHint,
                                size: 24,
                              ),
                              tooltip: isFeatured ? 'Remove Featured' : 'Mark as Featured',
                              onPressed: () async {
                                try {
                                  final dio = ref.read(apiClientProvider);
                                  await dio.put('/admin/turfs/$turfId/featured',
                                      queryParameters: {'isFeatured': !isFeatured});
                                  ref.invalidate(_adminTurfsProvider);
                                  ref.invalidate(adminStatsProvider);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(!isFeatured
                                          ? '⭐ Turf marked as Featured!'
                                          : 'Turf removed from Featured'),
                                    ),
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
                                  );
                                }
                              },
                            ),
                            Switch(
                              value: isActive,
                              activeThumbColor: AppColors.primary,
                              onChanged: (val) async {
                                try {
                                  final dio = ref.read(apiClientProvider);
                                  await dio.put('/admin/turfs/$turfId/status',
                                      queryParameters: {'isActive': val});
                                  ref.invalidate(_adminTurfsProvider);
                                  ref.invalidate(adminStatsProvider);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Turf ${val ? 'enabled' : 'disabled'}!')),
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to update status: $e'),
                                      backgroundColor: AppColors.error,
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        const Gap(10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isVerified ? AppColors.success : AppColors.warning)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isVerified ? Icons.verified_rounded : Icons.warning_amber_rounded,
                                    size: 14,
                                    color: isVerified ? AppColors.success : AppColors.warning,
                                  ),
                                  const Gap(6),
                                  Text(
                                    isVerified ? 'Verified' : 'Pending Verification',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isVerified ? AppColors.success : AppColors.warning,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _setVerified(context, ref, turfId, !isVerified),
                              icon: Icon(
                                isVerified ? Icons.gpp_bad_outlined : Icons.verified_outlined,
                                size: 16,
                              ),
                              label: Text(isVerified ? 'Revoke' : 'Verify Turf'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isVerified ? AppColors.error : AppColors.primary,
                                side: BorderSide(
                                  color: isVerified ? AppColors.error : AppColors.primary,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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
