import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';

class AdminHelpSupportScreen extends StatelessWidget {
  const AdminHelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas(context),
      appBar: AppBar(
        title: Text(
          'Help & Support',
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surfaceDark,
                borderRadius: BorderRadius.circular(AppRadii.panel),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.support_agent_rounded,
                    color: AppColors.primaryLight,
                    size: 28,
                  ),
                  Gap(12),
                  Text(
                    'Admin Support Center',
                    style: TextStyle(
                      color: AppColors.textPrimaryDark,
                      fontWeight: FontWeight.w500,
                      fontSize: 18,
                    ),
                  ),
                  Gap(6),
                  Text(
                    'Architecture overview and operations contacts for the Solapur Turf platform.',
                    style: TextStyle(
                      color: AppColors.textSecondaryDark,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const Gap(24),
            const _SectionHeader(
              label: 'System architecture',
              icon: Icons.account_tree_outlined,
            ),
            const Gap(12),
            const _InfoCard(
              icon: Icons.phone_android_rounded,
              title: 'Flutter application',
              subtitle: 'Cross-platform mobile app',
              detail: 'Flutter 3.x · Riverpod · GoRouter · Dio',
            ),
            const Gap(12),
            const _InfoCard(
              icon: Icons.dns_outlined,
              title: 'Spring Boot API',
              subtitle: 'REST backend with JWT authentication',
              detail: 'Java 21 · Spring Boot 3 · Spring Security · JPA',
            ),
            const Gap(12),
            const _InfoCard(
              icon: Icons.storage_outlined,
              title: 'PostgreSQL database',
              subtitle: 'Relational ledger storage',
              detail: 'PostgreSQL · Flyway migrations · UUID keys',
            ),
            const Gap(12),
            const _InfoCard(
              icon: Icons.payments_outlined,
              title: 'Razorpay gateway',
              subtitle: 'Online booking payment processing',
              detail: 'Test mode · Webhook signature verification',
            ),
            const Gap(24),
            const _SectionHeader(
              label: 'Quick help',
              icon: Icons.help_outline_rounded,
            ),
            const Gap(12),
            ..._faqs.map(
              (faq) => _FaqTile(question: faq['q']!, answer: faq['a']!),
            ),
            const Gap(24),
            const _SectionHeader(
              label: 'Vendor contacts',
              icon: Icons.contact_phone_outlined,
            ),
            const Gap(12),
            const _ContactTile(
              name: 'Platform support',
              email: 'support@solapurturf.com',
              role: 'General enquiries and technical issues',
              icon: Icons.email_outlined,
            ),
            const Gap(12),
            const _ContactTile(
              name: 'Razorpay support',
              email: 'support.razorpay.com',
              role: 'Payment gateway and refund reconciliation',
              icon: Icons.payment_outlined,
            ),
            const Gap(12),
            const _ContactTile(
              name: 'Infrastructure',
              email: 'devops@solapurturf.com',
              role: 'Server health and database operations',
              icon: Icons.dns_outlined,
            ),
            const Gap(24),
          ],
        ),
      ),
    );
  }

  static const List<Map<String, String>> _faqs = [
    {
      'q': 'How do I reset a user\'s password?',
      'a':
          'Users can request an OTP reset from the sign-in screen. Admins can also suspend or inspect accounts in User Management.',
    },
    {
      'q': 'How does the commission system work?',
      'a':
          'Set the commission percentage in Platform Settings. That percentage is deducted from captured booking amounts before owner settlements are queued.',
    },
    {
      'q': 'What does Maintenance Mode do?',
      'a':
          'When Maintenance Mode is active, new user registrations and bookings are paused while existing sessions remain active.',
    },
    {
      'q': 'How do I approve a new turf listing?',
      'a':
          'Review pending owner accounts under Owner Approvals, then verify and publish submitted turfs under Turf Management.',
    },
  ];
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  const _SectionHeader({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.inkSecondary(context), size: 18),
        const Gap(8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.inkSecondary(context),
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String detail;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.detail,
  });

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
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.raised(context),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Icon(icon, color: AppColors.accent(context), size: 20),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                const Gap(2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                const Gap(6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.raised(context),
                    borderRadius: BorderRadius.circular(AppRadii.tag),
                  ),
                  child: Text(
                    detail,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkSecondary(context),
                    ),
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

class _FaqTile extends StatefulWidget {
  final String question;
  final String answer;
  const _FaqTile({required this.question, required this.answer});

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _open = !_open),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.cardSurface(context),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: _open
                ? AppColors.accent(context)
                : AppColors.hairline(context),
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.help_outline_rounded,
                    color: AppColors.accent(context),
                    size: 18,
                  ),
                  const Gap(12),
                  Expanded(
                    child: Text(
                      widget.question,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                        color: AppColors.inkPrimary(context),
                      ),
                    ),
                  ),
                  Icon(
                    _open
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: AppColors.inkSecondary(context),
                  ),
                ],
              ),
            ),
            if (_open)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  widget.answer,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary(context),
                    height: 1.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final String name;
  final String email;
  final String role;
  final IconData icon;

  const _ContactTile({
    required this.name,
    required this.email,
    required this.role,
    required this.icon,
  });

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
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Icon(icon, color: AppColors.accent(context), size: 20),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                    color: AppColors.inkPrimary(context),
                  ),
                ),
                const Gap(2),
                Text(
                  role,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                const Gap(4),
                Text(
                  email,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.accent(context),
                    fontWeight: FontWeight.w500,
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
