import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/admin_providers.dart';

class AdminAuditLogScreen extends ConsumerWidget {
  const AdminAuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(adminAuditLogProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: Text(
          'Audit Log',
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 18,
            color: AppColors.inkPrimary(context),
          ),
        ),
        backgroundColor: AppColors.canvas(context),
        foregroundColor: AppColors.inkPrimary(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline(context)),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh audit log',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: () => ref.invalidate(adminAuditLogProvider),
          ),
        ],
      ),
      body: logsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: AppColors.accent(context)),
        ),
        error: (_, __) => AppErrorWidget(
          message: 'Failed to load audit log.',
          onRetry: () => ref.invalidate(adminAuditLogProvider),
        ),
        data: (logs) {
          if (logs.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.history_rounded,
              title: 'No audit logs yet',
              subtitle: 'Administrative actions and system events appear here.',
            );
          }

          return RefreshIndicator(
            color: AppColors.accent(context),
            onRefresh: () async => ref.invalidate(adminAuditLogProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: logs.length,
              itemBuilder: (_, i) {
                final log = logs[i];
                final actor = log['actor']?.toString() ?? 'SYSTEM';
                final action = log['action']?.toString() ?? '';
                final timestamp = log['timestamp']?.toString() ?? '';

                final isAdmin = actor == 'ADMIN';
                final color = isAdmin
                    ? AppColors.accent(context)
                    : AppColors.inkSecondary(context);
                final icon = isAdmin
                    ? Icons.admin_panel_settings_outlined
                    : Icons.dns_outlined;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.raised(context),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.hairline(context),
                            ),
                          ),
                          child: Icon(icon, color: color, size: 18),
                        ),
                        if (i < logs.length - 1)
                          Container(
                            width: 1,
                            height: 48,
                            color: AppColors.hairline(context),
                          ),
                      ],
                    ),
                    const Gap(12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusChip(label: actor, color: color),
                                const Spacer(),
                                Text(
                                  _formatTimestamp(timestamp),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.inkMuted(context),
                                    fontFeatures: kTabularNums,
                                  ),
                                ),
                              ],
                            ),
                            const Gap(6),
                            Text(
                              action,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.inkPrimary(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  String _formatTimestamp(String ts) {
    if (ts.isEmpty) return '';
    try {
      final dt = DateTime.parse(ts);
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${months[dt.month - 1]} ${dt.day}, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return ts.length > 16 ? ts.substring(0, 16) : ts;
    }
  }
}
