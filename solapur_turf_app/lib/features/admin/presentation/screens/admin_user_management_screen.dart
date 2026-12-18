import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/admin_providers.dart';
import 'admin_dashboard_screen.dart';

class AdminUserManagementScreen extends ConsumerStatefulWidget {
  const AdminUserManagementScreen({super.key});

  @override
  ConsumerState<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState
    extends ConsumerState<AdminUserManagementScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(adminAllUsersProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: Text(
          'User Management',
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
            tooltip: 'Refresh users',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: () => ref.invalidate(adminAllUsersProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: TextField(
              onChanged: (v) => setState(() => _search = v.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search by name or email',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor: AppColors.cardSurface(context),
              ),
              style: TextStyle(
                fontSize: 14,
                color: AppColors.inkPrimary(context),
              ),
            ),
          ),
          Expanded(
            child: usersAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                  color: AppColors.accent(context),
                ),
              ),
              error: (e, __) => AppErrorWidget(
                message: 'Failed to load users.',
                onRetry: () => ref.invalidate(adminAllUsersProvider),
              ),
              data: (users) {
                final filtered = _search.isEmpty
                    ? users
                    : users.where((u) {
                        final name =
                            (u['fullName'] ?? '').toString().toLowerCase();
                        final email =
                            (u['email'] ?? '').toString().toLowerCase();
                        return name.contains(_search) ||
                            email.contains(_search);
                      }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.people_outline_rounded,
                    title: 'No users found',
                    subtitle: 'No matching user accounts were returned.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Gap(12),
                  itemBuilder: (_, i) => _UserCard(
                    user: filtered[i],
                    onStatusChanged: (userId, isActive) =>
                        _toggleStatus(userId, isActive),
                    onDelete: (userId) => _deleteUser(userId),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleStatus(String userId, bool isActive) async {
    final dio = ref.read(apiClientProvider);
    try {
      await dio.patch('/users/$userId/status', data: {'isActive': isActive});
      ref.invalidate(adminAllUsersProvider);
      ref.invalidate(adminStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isActive ? 'User activated' : 'User suspended'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: isActive
                ? AppColors.positive(context)
                : AppColors.negative(context),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to update status'),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }

  Future<void> _deleteUser(String userId) async {
    final dio = ref.read(apiClientProvider);
    try {
      await dio.delete('/users/$userId');
      ref.invalidate(adminAllUsersProvider);
      ref.invalidate(adminStatsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('User deleted'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppColors.positive(context),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to delete user'),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }
}

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final Future<void> Function(String userId, bool isActive) onStatusChanged;
  final Future<void> Function(String userId) onDelete;

  const _UserCard({
    required this.user,
    required this.onStatusChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final name = user['fullName'] as String? ?? 'Unknown';
    final email = user['email'] as String? ?? '';
    final role = user['role'] as String? ?? 'USER';
    final isActive = (user['isActive'] ?? user['active']) as bool? ?? true;
    final userId = user['userId'] as String? ?? '';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    final Color roleColor = switch (role) {
      'ADMIN' => AppColors.inkPrimary(context),
      'OWNER' => AppColors.warning,
      _ => AppColors.accent(context),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: isActive
              ? AppColors.hairline(context)
              : AppColors.negative(context).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.raised(context),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.hairline(context)),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: roleColor,
                    fontSize: 16,
                  ),
                ),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: AppColors.inkPrimary(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Gap(8),
                        StatusChip(
                          label: role,
                          color: roleColor,
                        ),
                      ],
                    ),
                    const Gap(4),
                    Text(
                      email,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSecondary(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Gap(4),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isActive
                                ? AppColors.positive(context)
                                : AppColors.negative(context),
                          ),
                        ),
                        const Gap(6),
                        Expanded(
                          child: Text(
                            isActive ? 'Active' : 'Suspended',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: isActive
                                  ? AppColors.positive(context)
                                  : AppColors.negative(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (role != 'ADMIN') ...[
            const Gap(12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _confirmToggle(context, userId, isActive, name);
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    foregroundColor: isActive
                        ? AppColors.negative(context)
                        : AppColors.positive(context),
                    side: BorderSide(
                      color: isActive
                          ? AppColors.negative(context)
                          : AppColors.positive(context),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    isActive ? 'Suspend' : 'Activate',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Gap(8),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.negative(context),
                    size: 20,
                  ),
                  tooltip: 'Delete user',
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    _confirmDelete(context, userId, name);
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _confirmToggle(
    BuildContext context,
    String userId,
    bool isActive,
    String name,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardSurface(dialogContext),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.panel),
        ),
        title: Text(
          isActive ? 'Suspend user?' : 'Activate user?',
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: AppColors.inkPrimary(dialogContext),
          ),
        ),
        content: Text(
          isActive
              ? 'Suspend "$name"? They will not be able to sign in.'
              : 'Reactivate "$name"? They will regain account access.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.inkSecondary(dialogContext),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isActive
                  ? AppColors.negative(dialogContext)
                  : AppColors.positive(dialogContext),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              onStatusChanged(userId, !isActive);
            },
            child: Text(isActive ? 'Suspend' : 'Activate'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, String userId, String name) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardSurface(dialogContext),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.panel),
        ),
        title: Text(
          'Delete user?',
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: AppColors.inkPrimary(dialogContext),
          ),
        ),
        content: Text(
          'Permanently delete "$name"? This action cannot be undone.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.inkSecondary(dialogContext),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.negative(dialogContext),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              onDelete(userId);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
