import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';

class AdminPushNotificationScreen extends ConsumerStatefulWidget {
  const AdminPushNotificationScreen({super.key});

  @override
  ConsumerState<AdminPushNotificationScreen> createState() =>
      _AdminPushNotificationScreenState();
}

class _AdminPushNotificationScreenState
    extends ConsumerState<AdminPushNotificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  String _audience = 'ALL';
  bool _sending = false;

  static const _audiences = ['ALL', 'USERS', 'OWNERS'];
  static const _audienceLabels = {
    'ALL': 'All users',
    'USERS': 'Players only',
    'OWNERS': 'Turf owners',
  };
  static const _audienceIcons = {
    'ALL': Icons.public_rounded,
    'USERS': Icons.sports_soccer_rounded,
    'OWNERS': Icons.storefront_outlined,
  };

  @override
  void dispose() {
    _titleCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: Text(
          'Push Notifications',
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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceDark,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      color: AppColors.primaryLight,
                      size: 24,
                    ),
                    Gap(12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Broadcast notification',
                            style: TextStyle(
                              color: AppColors.textPrimaryDark,
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                            ),
                          ),
                          Gap(2),
                          Text(
                            'Send an alert to your selected audience',
                            style: TextStyle(
                              color: AppColors.textSecondaryDark,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(24),
              Text(
                'Target audience',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              const Gap(12),
              Row(
                children: _audiences.map((a) {
                  final selected = _audience == a;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: a != 'OWNERS' ? 8 : 0),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _audience = a);
                        },
                        child: AnimatedContainer(
                          duration: AppMotion.menu,
                          curve: AppMotion.curve,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.accent(context)
                                : AppColors.cardSurface(context),
                            borderRadius:
                                BorderRadius.circular(AppRadii.control),
                            border: Border.all(
                              color: selected
                                  ? AppColors.accent(context)
                                  : AppColors.hairline(context),
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _audienceIcons[a]!,
                                color: selected
                                    ? Colors.white
                                    : AppColors.inkSecondary(context),
                                size: 20,
                              ),
                              const Gap(6),
                              Text(
                                _audienceLabels[a]!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.inkSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const Gap(24),
              Text(
                'Notification title',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              const Gap(8),
              TextFormField(
                controller: _titleCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.inkPrimary(context),
                ),
                decoration: const InputDecoration(
                  hintText: 'e.g. Weekend slot schedule update',
                  prefixIcon: Icon(Icons.title_rounded, size: 18),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Title is required' : null,
                maxLength: 60,
              ),
              const Gap(16),
              Text(
                'Message body',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkSecondary(context),
                ),
              ),
              const Gap(8),
              TextFormField(
                controller: _messageCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.inkPrimary(context),
                ),
                decoration: const InputDecoration(
                  hintText: 'Write the announcement details',
                  prefixIcon: Icon(Icons.message_outlined, size: 18),
                ),
                maxLines: 4,
                maxLength: 200,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Message is required'
                    : null,
              ),
              const Gap(20),
              if (_titleCtrl.text.isNotEmpty ||
                  _messageCtrl.text.isNotEmpty) ...[
                Text(
                  'Preview',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                const Gap(8),
                _NotificationPreview(
                  title: _titleCtrl.text,
                  message: _messageCtrl.text,
                ),
                const Gap(20),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _sendBroadcast,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _sending ? 'Sending broadcast' : 'Send broadcast',
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 15,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent(context),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendBroadcast() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.mediumImpact();
    setState(() => _sending = true);

    try {
      final dio = ref.read(apiClientProvider);
      await dio.post('/admin/notifications/broadcast', data: {
        'title': _titleCtrl.text.trim(),
        'message': _messageCtrl.text.trim(),
        'audience': _audience,
      });

      if (mounted) {
        setState(() => _sending = false);
        _titleCtrl.clear();
        _messageCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_outline_rounded,
                    color: Colors.white, size: 18),
                Gap(8),
                Text('Broadcast sent'),
              ],
            ),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (_) {
      setState(() => _sending = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to send broadcast'),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }
}

class _NotificationPreview extends StatelessWidget {
  final String title;
  final String message;
  const _NotificationPreview({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Icon(
              Icons.notifications_outlined,
              color: AppColors.accent(context),
              size: 18,
            ),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Notification title' : title,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                const Gap(4),
                Text(
                  message.isEmpty ? 'Your message preview' : message,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary(context),
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
