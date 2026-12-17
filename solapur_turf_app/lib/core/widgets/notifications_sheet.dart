import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../errors/failures.dart';
import '../network/api_client.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import 'app_widgets.dart';

class NotificationsBottomSheet {
  NotificationsBottomSheet._();

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _NotificationsSheetBody(),
    );
  }
}

class _NotificationsSheetBody extends ConsumerWidget {
  const _NotificationsSheetBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifsAsync = ref.watch(myNotificationsProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: AppColors.backgroundLight,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const Gap(12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.dividerLight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Gap(16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Notifications',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () async {
                    try {
                      await ref.read(apiClientProvider).patch('/notifications/read-all');
                      ref.invalidate(myNotificationsProvider);
                    } catch (_) {}
                  },
                  child: const Text('Mark all read'),
                ),
              ],
            ),
          ),
          const Gap(8),
          Expanded(
            child: notifsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (e, _) => AppErrorWidget(
                message: e is Failure ? e.userMessage : e.toString(),
                onRetry: () => ref.invalidate(myNotificationsProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(myNotificationsProvider),
                    child: ListView(
                      children: const [
                        SizedBox(height: 80),
                        EmptyStateWidget(
                          icon: Icons.notifications_none_rounded,
                          title: 'No Notifications Yet',
                          subtitle: 'Booking updates and platform alerts will appear here.',
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(myNotificationsProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final n = items[i];
                      final id = n['id']?.toString() ?? '';
                      final title = n['title']?.toString() ?? 'Alert';
                      final body = n['message']?.toString() ?? '';
                      final isRead = n['isRead'] == true || n['read'] == true;
                      final created = _shortTime(n['createdAt']?.toString());

                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          if (!isRead && id.isNotEmpty) {
                            try {
                              await ref.read(apiClientProvider).patch('/notifications/$id/read');
                              ref.invalidate(myNotificationsProvider);
                            } catch (_) {}
                          }
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: !isRead
                                ? AppColors.primaryContainer.withValues(alpha: 0.3)
                                : AppColors.surfaceLight,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: !isRead
                                  ? AppColors.primary.withValues(alpha: 0.25)
                                  : AppColors.dividerLight,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const Gap(8),
                                  Text(
                                    created,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textHint,
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(4),
                              Text(
                                body,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryLight,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _shortTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return '';
    }
  }
}
