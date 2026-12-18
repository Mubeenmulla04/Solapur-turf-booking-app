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
    final accent = AppColors.accent(context);

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: BoxDecoration(
        color: AppColors.canvas(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.panel),
        ),
        border: Border(
          top: BorderSide(color: AppColors.hairline(context)),
        ),
      ),
      child: Column(
        children: [
          const Gap(12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.hairline(context),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const Gap(16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Notifications',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    try {
                      await ref
                          .read(apiClientProvider)
                          .patch('/notifications/read-all');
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
              loading: () => Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: accent,
                ),
              ),
              error: (e, _) => AppErrorWidget(
                message: e is Failure ? e.userMessage : e.toString(),
                onRetry: () => ref.invalidate(myNotificationsProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return RefreshIndicator(
                    color: accent,
                    onRefresh: () async => ref.invalidate(myNotificationsProvider),
                    child: ListView(
                      children: const [
                        SizedBox(height: 80),
                        EmptyStateWidget(
                          icon: Icons.notifications_none_rounded,
                          title: 'No notifications',
                          subtitle: 'Booking updates and platform alerts will appear here.',
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  color: accent,
                  onRefresh: () async => ref.invalidate(myNotificationsProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final n = items[i];
                      final id = n['id']?.toString() ?? '';
                      final title = n['title']?.toString() ?? 'Alert';
                      final body = n['message']?.toString() ?? '';
                      final isRead = n['isRead'] == true || n['read'] == true;
                      final created = _shortTime(n['createdAt']?.toString());

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          onTap: () async {
                            if (!isRead && id.isNotEmpty) {
                              try {
                                await ref
                                    .read(apiClientProvider)
                                    .patch('/notifications/$id/read');
                                ref.invalidate(myNotificationsProvider);
                              } catch (_) {}
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: !isRead
                                  ? AppColors.accentSoft(context)
                                  : AppColors.cardSurface(context),
                              borderRadius: BorderRadius.circular(AppRadii.card),
                              border: Border.all(
                                color: !isRead
                                    ? accent.withValues(alpha: 0.3)
                                    : AppColors.hairline(context),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          if (!isRead) ...[
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: accent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const Gap(8),
                                          ],
                                          Expanded(
                                            child: Text(
                                              title,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w500,
                                                fontSize: 14,
                                                color: AppColors.inkPrimary(
                                                  context,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Gap(8),
                                    Text(
                                      created,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontFeatures: kTabularNums,
                                        color: AppColors.inkMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                                const Gap(4),
                                Text(
                                  body,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.inkSecondary(context),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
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
