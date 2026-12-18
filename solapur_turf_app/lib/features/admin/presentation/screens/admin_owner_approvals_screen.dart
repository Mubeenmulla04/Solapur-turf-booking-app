import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import 'admin_dashboard_screen.dart';

final pendingOwnersProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  final res = await dio.get(
    '/admin/owners/pending',
    options: Options(extra: {'refresh': true}),
  );
  if (res.data is Map && res.data['data'] is List) {
    return List<Map<String, dynamic>>.from(res.data['data']);
  }
  return [];
});

class AdminOwnerApprovalsScreen extends ConsumerWidget {
  const AdminOwnerApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownersAsync = ref.watch(pendingOwnersProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.inkPrimary(context),
                        size: 20,
                      ),
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/admin/dashboard');
                        }
                      },
                    ),
                    const Gap(4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pending approvals',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                              color: AppColors.inkPrimary(context),
                            ),
                          ),
                          Text(
                            'Review new turf owner registrations',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.inkSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh list',
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: AppColors.accent(context),
                      ),
                      onPressed: () => ref.invalidate(pendingOwnersProvider),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.hairline(context)),
              Expanded(
                child: ownersAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accent(context),
                    ),
                  ),
                  error: (e, _) => AppErrorWidget(
                    message: 'Failed to load pending owner requests.',
                    onRetry: () => ref.invalidate(pendingOwnersProvider),
                  ),
                  data: (owners) {
                    if (owners.isEmpty) {
                      return const EmptyStateWidget(
                        icon: Icons.check_circle_outline_rounded,
                        title: 'No pending approvals',
                        subtitle: 'All owner registrations have been reviewed.',
                      );
                    }

                    return RefreshIndicator(
                      color: AppColors.accent(context),
                      onRefresh: () async =>
                          ref.invalidate(pendingOwnersProvider),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: owners.length,
                        separatorBuilder: (_, __) => const Gap(16),
                        itemBuilder: (context, index) =>
                            _OwnerRequestCard(owner: owners[index]),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerRequestCard extends ConsumerStatefulWidget {
  final Map<String, dynamic> owner;
  const _OwnerRequestCard({required this.owner});

  @override
  ConsumerState<_OwnerRequestCard> createState() => _OwnerRequestCardState();
}

class _OwnerRequestCardState extends ConsumerState<_OwnerRequestCard> {
  bool _isLoading = false;

  Future<void> _processRequest(bool approve) async {
    setState(() => _isLoading = true);
    final dio = ref.read(apiClientProvider);
    final ownerId = widget.owner['ownerId'];

    try {
      if (approve) {
        await dio.put('/admin/owners/$ownerId/approve');
        _showSnack('Owner approved', isError: false);
      } else {
        await dio.put(
          '/admin/owners/$ownerId/reject',
          data: {'reason': 'Rejected by admin on review'},
        );
        _showSnack('Owner request rejected', isError: false);
      }
      ref.invalidate(pendingOwnersProvider);
      ref.invalidate(adminStatsProvider);
    } on DioException catch (e) {
      _showSnack(
        e.response?.data?['message'] ?? 'Failed to process request',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError
            ? AppColors.negative(context)
            : AppColors.positive(context),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _viewDocument(BuildContext context, String relativeUrl) {
    if (relativeUrl.isEmpty) return;
    final baseDomain = AppConstants.apiBaseUrl.replaceAll('/api', '');
    final fullUrl = relativeUrl.startsWith('http')
        ? relativeUrl
        : '$baseDomain$relativeUrl';

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.cardSurface(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.panel),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Document preview',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(ctx),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.inkSecondary(ctx),
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Gap(8),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.card),
                child: InteractiveViewer(
                  child: Image.network(
                    fullUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return SizedBox(
                        height: 260,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.accent(ctx),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (c, e, s) => Container(
                      height: 180,
                      color: AppColors.raised(ctx),
                      alignment: Alignment.center,
                      child: Text(
                        'Failed to load document preview',
                        style: TextStyle(color: AppColors.negative(ctx)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentSection(BuildContext context) {
    final docs =
        widget.owner['verificationDocuments'] as Map<String, dynamic>? ?? {};
    if (docs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'No documents uploaded yet',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.inkMuted(context),
          ),
        ),
      );
    }

    final docList = [
      {'key': 'panDoc', 'label': 'PAN card'},
      {'key': 'gstDoc', 'label': 'GST cert'},
      {'key': 'leaseDoc', 'label': 'Lease agreement'},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: docList.map((d) {
          final url = docs[d['key']]?.toString();
          final isUploaded = url != null && url.isNotEmpty;

          return ActionChip(
            avatar: Icon(
              isUploaded
                  ? Icons.description_outlined
                  : Icons.warning_amber_rounded,
              size: 16,
              color: isUploaded
                  ? AppColors.positive(context)
                  : AppColors.inkMuted(context),
            ),
            label: Text(
              d['label']!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isUploaded
                    ? AppColors.inkPrimary(context)
                    : AppColors.inkMuted(context),
              ),
            ),
            backgroundColor: isUploaded
                ? AppColors.accentSoft(context)
                : AppColors.raised(context),
            side: BorderSide(color: AppColors.hairline(context)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.tag),
            ),
            onPressed: isUploaded ? () => _viewDocument(context, url) : null,
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final businessName =
        widget.owner['businessName'] ?? 'Unnamed business';
    final name = widget.owner['userName'] ?? 'Unknown user';
    final email = widget.owner['userEmail'] ?? 'No email';
    final phone =
        widget.owner['contactNumber'] ?? widget.owner['userPhone'] ?? '';
    final city = widget.owner['city'] ?? 'Solapur';
    final state = widget.owner['state'] ?? 'Maharashtra';
    final gst = widget.owner['gstNumber'] ?? 'Not provided';
    final pan = widget.owner['panNumber'] ?? 'Not provided';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.raised(context),
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: AppColors.hairline(context)),
                ),
                child: const Icon(
                  Icons.stadium_outlined,
                  color: AppColors.warning,
                  size: 22,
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
                            businessName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: AppColors.inkPrimary(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Gap(8),
                        const StatusChip(
                          label: 'Pending',
                          color: AppColors.warning,
                        ),
                      ],
                    ),
                    const Gap(4),
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(16),
          Divider(color: AppColors.hairline(context), height: 1),
          const Gap(16),
          _InfoNode(
            icon: Icons.alternate_email_rounded,
            label: 'Email address',
            value: email,
          ),
          _InfoNode(
            icon: Icons.phone_outlined,
            label: 'Contact number',
            value: phone.isEmpty ? 'Not provided' : phone,
          ),
          _InfoNode(
            icon: Icons.location_on_outlined,
            label: 'Location',
            value: '$city, $state',
          ),
          _InfoNode(
            icon: Icons.percent_rounded,
            label: 'GST number',
            value: gst,
          ),
          _InfoNode(
            icon: Icons.badge_outlined,
            label: 'PAN number',
            value: pan,
          ),
          const Gap(8),
          Text(
            'Verification documents',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.inkSecondary(context),
            ),
          ),
          const Gap(4),
          _buildDocumentSection(context),
          const Gap(16),
          if (_isLoading)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accent(context),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _processRequest(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.negative(context),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      side: BorderSide(color: AppColors.negative(context)),
                    ),
                    child: const Text(
                      'Reject',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _processRequest(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent(context),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'Approve owner',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _InfoNode extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoNode({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.inkMuted(context)),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted(context),
                  ),
                ),
                const Gap(2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.inkPrimary(context),
                    fontWeight: FontWeight.w500,
                    fontFeatures: kTabularNums,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
