import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gap/gap.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';
import 'otp_login_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();

  // Step 1 — Account
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  String _selectedRole = 'USER';

  // Step 2 — Owner Business
  final _bizNameCtrl = TextEditingController();
  final _bizPhoneCtrl = TextEditingController();
  final _addr1Ctrl = TextEditingController();
  final _addr2Ctrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _bankAccCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  final _panCtrl = TextEditingController();

  int _step = 1;
  bool _googleLoading = false;
  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: AppMotion.enter);
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: AppMotion.curve);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: AppMotion.curve));
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _bizNameCtrl.dispose();
    _bizPhoneCtrl.dispose();
    _addr1Ctrl.dispose();
    _addr2Ctrl.dispose();
    _upiCtrl.dispose();
    _bankAccCtrl.dispose();
    _ifscCtrl.dispose();
    _gstCtrl.dispose();
    _panCtrl.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (!_step1Key.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    if (_selectedRole == 'OWNER') {
      _animCtrl.reset();
      setState(() => _step = 2);
      _animCtrl.forward();
    } else {
      _submitForm();
    }
  }

  void _goBack() {
    _animCtrl.reset();
    setState(() => _step = 1);
    _animCtrl.forward();
  }

  Future<void> _submitForm() async {
    if (_selectedRole == 'OWNER' && !_step2Key.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    await ref.read(authNotifierProvider.notifier).register(
          email: _emailCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          password: _passwordCtrl.text,
          fullName: _nameCtrl.text.trim(),
          role: _selectedRole,
          businessName: _v(_bizNameCtrl),
          contactNumber: _v(_bizPhoneCtrl),
          addressLine1: _v(_addr1Ctrl),
          addressLine2: _v(_addr2Ctrl),
          city: 'Solapur',
          stateProvince: 'Maharashtra',
          pinCode: '413001',
          upiId: _v(_upiCtrl),
          bankAccountNumber: _v(_bankAccCtrl),
          ifscCode: _v(_ifscCtrl),
          gstNumber: _v(_gstCtrl),
          panNumber: _v(_panCtrl),
        );
  }

  String? _v(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _signUpWithGoogle() async {
    HapticFeedback.lightImpact();
    setState(() => _googleLoading = true);
    final result =
        await ref.read(authNotifierProvider.notifier).signInWithGoogle();
    if (!mounted) return;
    setState(() => _googleLoading = false);

    result.fold(
      (failure) {
        HapticFeedback.vibrate();
        _showErrorSnack(failure.userMessage);
      },
      (response) {
        if (response == null) return;
        HapticFeedback.heavyImpact();
        if (response.needsProfileCompletion) {
          context.push(
            '/auth/otp-login',
            extra: OtpAuthFlowArgs(
              identifier: response.verifiedIdentifier ?? '',
              completionChallenge: response,
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authNotifierProvider, (_, next) {
      next.whenData((state) {
        state.mapOrNull(
          error: (e) {
            HapticFeedback.vibrate();
            _showErrorSnack(e.message);
          },
          authenticated: (s) {
            HapticFeedback.heavyImpact();
            context.go('/user/dashboard');
          },
          pendingApproval: (_) {
            HapticFeedback.heavyImpact();
            _showPendingDialog();
          },
        );
      });
    });

    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState.isLoading || _googleLoading;
    final size = MediaQuery.of(context).size;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: Stack(
          children: [
            AuthBackground(size: size),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.inkPrimary(context),
                            size: 20,
                          ),
                          onPressed: () =>
                              _step == 2 ? _goBack() : context.go('/auth/login'),
                        ),
                        const Spacer(),
                        if (_selectedRole == 'OWNER')
                          _StepIndicator(step: _step),
                      ],
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: AppMotion.enter,
                      switchInCurve: AppMotion.curve,
                      switchOutCurve: AppMotion.curve,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.03, 0),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _step == 1
                          ? _buildStep1(isLoading, key: const ValueKey('s1'))
                          : _buildStep2(isLoading, key: const ValueKey('s2')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 1: Account Info ──────────────────────────────────────────────────

  Widget _buildStep1(bool isLoading, {required Key key}) {
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final accent = AppColors.accent(context);

    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Gap(8),
              Text(
                'Create account',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                  color: inkPrimary,
                ),
              ),
              const Gap(8),
              Text(
                'Set up your player or venue owner profile in Solapur',
                style: TextStyle(
                  fontSize: 15,
                  color: inkSecondary,
                  height: 1.45,
                ),
              ),
              const Gap(20),

              if (_selectedRole == 'USER') ...[
                GoogleContinueButton(
                  label: 'Sign up with Google',
                  isLoading: _googleLoading,
                  onPressed: isLoading ? null : _signUpWithGoogle,
                ),
                const Gap(10),
                OutlinedButton.icon(
                  onPressed: isLoading
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          context.go('/auth/login');
                        },
                  icon: Icon(Icons.sms_outlined, size: 18, color: accent),
                  label: const Text('Quick sign up with Mobile / Email OTP'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                  ),
                ),
                const Gap(18),
                Row(
                  children: [
                    Expanded(
                      child: Divider(color: AppColors.hairline(context)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'or fill details below',
                        style: TextStyle(color: inkMuted, fontSize: 12),
                      ),
                    ),
                    Expanded(
                      child: Divider(color: AppColors.hairline(context)),
                    ),
                  ],
                ),
                const Gap(18),
              ] else
                const Gap(4),

              AuthGlassCard(
                child: Form(
                  key: _step1Key,
                  child: Column(
                    children: [
                      AuthTextField(
                        label: 'Full name',
                        hint: 'Aarav Patil',
                        controller: _nameCtrl,
                        validator: (v) =>
                            AppValidators.required(v, fieldName: 'Full name'),
                        prefixIcon: Icons.person_outline_rounded,
                        enabled: !isLoading,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'Email address',
                        hint: 'player@team.com',
                        controller: _emailCtrl,
                        validator: AppValidators.email,
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: Icons.alternate_email_rounded,
                        enabled: !isLoading,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'Mobile number',
                        hint: '98765 43210',
                        controller: _phoneCtrl,
                        validator: AppValidators.phone,
                        keyboardType: TextInputType.phone,
                        prefixIcon: Icons.phone_outlined,
                        enabled: !isLoading,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'Password',
                        hint: 'Minimum 8 characters',
                        controller: _passwordCtrl,
                        validator: AppValidators.password,
                        obscureText: _obscurePassword,
                        prefixIcon: Icons.lock_outline_rounded,
                        enabled: !isLoading,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: inkMuted,
                            size: 18,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Gap(24),

              const _SectionLabel('Account type'),
              const Gap(12),
              _RoleSelector(
                selected: _selectedRole,
                onChanged:
                    isLoading ? null : (r) => setState(() => _selectedRole = r),
              ),
              const Gap(24),

              AuthGreenButton(
                label: _selectedRole == 'OWNER'
                    ? 'Continue to Business Info'
                    : 'Create Account',
                isLoading: isLoading,
                onPressed: isLoading ? null : _nextStep,
              ),
              const Gap(20),

              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Already registered? ',
                    style: TextStyle(color: inkSecondary, fontSize: 14),
                  ),
                  TextButton(
                    onPressed: isLoading
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            context.go('/auth/login');
                          },
                    child: Text(
                      'Sign in',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const Gap(32),
            ],
          ),
        ),
      ),
    );
  }

  // ── Step 2: Owner Business Info ───────────────────────────────────────────

  Widget _buildStep2(bool isLoading, {required Key key}) {
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);

    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: Form(
            key: _step2Key,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Gap(8),
                Text(
                  'Business details',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                    color: inkPrimary,
                  ),
                ),
                const Gap(8),
                Text(
                  'Provide your venue details for verification and settlement setup',
                  style: TextStyle(
                    fontSize: 15,
                    color: inkSecondary,
                    height: 1.45,
                  ),
                ),
                const Gap(24),

                const _SectionHeading(
                    label: 'Business information',
                    icon: Icons.business_outlined),
                const Gap(12),
                AuthGlassCard(
                  child: Column(
                    children: [
                      AuthTextField(
                        label: 'Turf or business name *',
                        hint: 'Raj Sports Arena',
                        controller: _bizNameCtrl,
                        validator: (v) => AppValidators.required(
                          v,
                          fieldName: 'Business name',
                        ),
                        prefixIcon: Icons.stadium_outlined,
                        enabled: !isLoading,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'Business contact *',
                        hint: '98765 43210',
                        controller: _bizPhoneCtrl,
                        validator: AppValidators.phone,
                        keyboardType: TextInputType.phone,
                        prefixIcon: Icons.phone_in_talk_outlined,
                        enabled: !isLoading,
                      ),
                    ],
                  ),
                ),
                const Gap(24),

                const _SectionHeading(
                    label: 'Turf address', icon: Icons.location_on_outlined),
                const Gap(12),
                AuthGlassCard(
                  child: Column(
                    children: [
                      AuthTextField(
                        label: 'Address line 1 *',
                        hint: '123 Sports Street',
                        controller: _addr1Ctrl,
                        validator: (v) =>
                            AppValidators.required(v, fieldName: 'Address'),
                        prefixIcon: Icons.location_on_outlined,
                        enabled: !isLoading,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'Address line 2',
                        hint: 'Near Main Market (Optional)',
                        controller: _addr2Ctrl,
                        prefixIcon: Icons.add_location_alt_outlined,
                        enabled: !isLoading,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const Gap(16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.accentSoft(context),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.location_city_outlined,
                                color: accent, size: 18),
                            const Gap(12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Location',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: accent,
                                  ),
                                ),
                                const Gap(4),
                                Text(
                                  'Solapur, Maharashtra — 413001',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: kTabularNums,
                                    color: inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(24),

                const _SectionHeading(
                    label: 'Payment and settlement',
                    icon: Icons.account_balance_wallet_outlined),
                const Gap(8),
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: hairline),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: accent, size: 18),
                      const Gap(8),
                      Expanded(
                        child: Text(
                          'Booking earnings are settled to your UPI or bank account',
                          style: TextStyle(
                            color: inkSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AuthGlassCard(
                  child: Column(
                    children: [
                      AuthTextField(
                        label: 'UPI ID *',
                        hint: 'yourname@upi',
                        controller: _upiCtrl,
                        validator: (v) =>
                            AppValidators.required(v, fieldName: 'UPI ID'),
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: Icons.account_balance_wallet_outlined,
                        enabled: !isLoading,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'Bank account number',
                        hint: '1234567890 (Optional)',
                        controller: _bankAccCtrl,
                        keyboardType: TextInputType.number,
                        prefixIcon: Icons.account_balance_outlined,
                        enabled: !isLoading,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'IFSC code',
                        hint: 'SBIN0001234 (Optional)',
                        controller: _ifscCtrl,
                        prefixIcon: Icons.code_rounded,
                        enabled: !isLoading,
                      ),
                    ],
                  ),
                ),
                const Gap(24),

                const _SectionHeading(
                    label: 'Tax information (Optional)',
                    icon: Icons.receipt_long_outlined),
                const Gap(12),
                AuthGlassCard(
                  child: Column(
                    children: [
                      AuthTextField(
                        label: 'GST number',
                        hint: '29ABCDE1234F1Z5',
                        controller: _gstCtrl,
                        prefixIcon: Icons.receipt_long_outlined,
                        enabled: !isLoading,
                      ),
                      const Gap(16),
                      AuthTextField(
                        label: 'PAN number',
                        hint: 'ABCDE1234F',
                        controller: _panCtrl,
                        prefixIcon: Icons.credit_card_outlined,
                        enabled: !isLoading,
                      ),
                    ],
                  ),
                ),
                const Gap(24),

                AuthGreenButton(
                  label: 'Submit for Admin Approval',
                  isLoading: isLoading,
                  onPressed: isLoading ? null : _submitForm,
                ),
                const Gap(32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Dialogs & Snacks ──────────────────────────────────────────────────────

  void _showPendingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  color: AppColors.warning.withValues(alpha: 0.1),
                ),
                child: const Icon(Icons.pending_actions_rounded,
                    color: AppColors.warning, size: 24),
              ),
              const Gap(20),
              Text(
                'Application submitted',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: AppColors.inkPrimary(context),
                ),
                textAlign: TextAlign.center,
              ),
              const Gap(12),
              Text(
                'Your venue owner account is under review. An administrator will verify your details within 24–48 hours before you can list turfs.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.inkSecondary(context),
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const Gap(24),
              AuthGreenButton(
                label: 'Back to Login',
                isLoading: false,
                onPressed: () {
                  Navigator.of(context).pop();
                  ref
                      .read(authNotifierProvider.notifier)
                      .resetToUnauthenticated();
                  context.go('/auth/login');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showErrorSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Colors.white, size: 18),
            const Gap(8),
            Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
          ],
        ),
        backgroundColor: AppColors.negative(context),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          color: AppColors.inkSecondary(context),
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  final String label;
  final IconData icon;
  const _SectionHeading({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.inkSecondary(context), size: 18),
        const Gap(8),
        Text(
          label,
          style: TextStyle(
            color: AppColors.inkPrimary(context),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _StepIndicator extends StatelessWidget {
  final int step;
  const _StepIndicator({required this.step});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          _dot(context, 1, step >= 1),
          Container(
            width: 20,
            height: 1,
            color: step >= 2 ? accent : hairline,
          ),
          _dot(context, 2, step >= 2),
        ],
      ),
    );
  }

  Widget _dot(BuildContext context, int n, bool active) {
    final accent = AppColors.accent(context);
    final isDark = AppColors.isDark(context);
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? accent : Colors.transparent,
        border: Border.all(
          color: active ? accent : AppColors.hairline(context),
        ),
      ),
      child: Center(
        child: Text(
          '$n',
          style: TextStyle(
            color: active
                ? (isDark ? AppColors.backgroundDark : Colors.white)
                : AppColors.inkMuted(context),
            fontSize: 12,
            fontWeight: FontWeight.w500,
            fontFeatures: kTabularNums,
          ),
        ),
      ),
    );
  }
}

class _RoleSelector extends StatelessWidget {
  final String selected;
  final void Function(String)? onChanged;
  const _RoleSelector({required this.selected, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    final roles = [
      ('USER', 'Player', Icons.sports_soccer_outlined, 'Book pitches & join events'),
      ('OWNER', 'Turf Owner', Icons.stadium_outlined, 'List and manage venues'),
    ];

    return Row(
      children: roles.map((r) {
        final isSelected = selected == r.$1;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: r.$1 == 'USER' ? 8 : 0,
              left: r.$1 == 'OWNER' ? 8 : 0,
            ),
            child: GestureDetector(
              onTap: onChanged != null
                  ? () {
                      HapticFeedback.lightImpact();
                      onChanged!(r.$1);
                    }
                  : null,
              child: AnimatedContainer(
                duration: AppMotion.fast,
                curve: AppMotion.curve,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.accentSoft(context)
                      : AppColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(
                    color: isSelected ? accent : hairline,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        color: isSelected
                            ? accent.withValues(alpha: 0.14)
                            : AppColors.raised(context),
                      ),
                      child: Icon(
                        r.$3,
                        size: 20,
                        color: isSelected ? accent : inkSecondary,
                      ),
                    ),
                    const Gap(12),
                    Text(
                      r.$2,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: inkPrimary,
                      ),
                    ),
                    const Gap(4),
                    Text(
                      r.$4,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: inkSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
