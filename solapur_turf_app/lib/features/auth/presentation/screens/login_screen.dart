import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';
import 'otp_login_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _otpFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _otpIdentifierCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  int _authMode = 0; // 0 = Quick OTP, 1 = Password
  bool _obscurePassword = true;
  bool _otpLoading = false;
  bool _googleLoading = false;
  bool _passwordLoading = false;
  bool _looksLikePhone = false;

  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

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
    _otpIdentifierCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  void _onOtpIdentifierChanged(String val) {
    final trimmed = val.trim();
    final numericOnly = RegExp(r'^[+0-9\s-]{3,}$').hasMatch(trimmed);
    if (numericOnly != _looksLikePhone) {
      setState(() => _looksLikePhone = numericOnly);
    }
  }

  String? _validateOtpIdentifier(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return 'Enter your 10-digit mobile number or email';
    if (raw.contains('@') || RegExp(r'[a-zA-Z]').hasMatch(raw)) {
      return AppValidators.email(raw);
    }
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length != 10) {
      return 'Enter a valid 10-digit mobile number or email address';
    }
    return null;
  }

  Future<void> _sendOtp() async {
    if (!_otpFormKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    final identifier = _otpIdentifierCtrl.text.trim();
    setState(() => _otpLoading = true);

    final result = await ref
        .read(authNotifierProvider.notifier)
        .requestAuthOtp(identifier: identifier);

    if (!mounted) return;
    setState(() => _otpLoading = false);

    result.fold(
      (failure) {
        HapticFeedback.vibrate();
        _showErrorSnack(failure.userMessage);
      },
      (challenge) {
        HapticFeedback.selectionClick();
        context.push(
          '/auth/otp-login',
          extra: OtpAuthFlowArgs(
            identifier: identifier,
            challenge: challenge,
          ),
        );
      },
    );
  }

  Future<void> _submitPassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    setState(() => _passwordLoading = true);
    try {
      await ref.read(authNotifierProvider.notifier).login(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
    } finally {
      if (mounted) setState(() => _passwordLoading = false);
    }
  }

  Future<void> _continueWithGoogle() async {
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
        if (response == null) return; // User closed Google picker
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
      next.when(
        loading: () {},
        error: (err, _) {
          HapticFeedback.vibrate();
          _showErrorSnack(err.toString());
        },
        data: (state) {
          state.mapOrNull(
            error: (e) {
              HapticFeedback.vibrate();
              _showErrorSnack(e.message);
            },
            authenticated: (s) {
              HapticFeedback.heavyImpact();
              final route = switch (s.user.role.name.toUpperCase()) {
                'OWNER' => '/owner/dashboard',
                'ADMIN' => '/admin/dashboard',
                _ => '/user/dashboard',
              };
              context.go(route);
            },
          );
        },
      );
    });

    final isBusy = _otpLoading || _googleLoading || _passwordLoading;
    final size = MediaQuery.of(context).size;
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final inkMuted = AppColors.inkMuted(context);
    final hairline = AppColors.hairline(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: Stack(
          children: [
            AuthBackground(size: size),
            SafeArea(
              child: SingleChildScrollView(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Gap(18),
                          _ModernAuthHeroHeader(accent: accent),
                          const Gap(24),
                          Text(
                            'Sign in or sign up',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                              height: 1.12,
                              color: inkPrimary,
                            ),
                          ),
                          const Gap(6),
                          Text(
                            'Book Solapur turfs in seconds with mobile OTP, Google, or password',
                            style: TextStyle(
                              fontSize: 14,
                              color: inkSecondary,
                              height: 1.4,
                            ),
                          ),
                          const Gap(20),
                          AuthModeSegmentedSwitch(
                            labels: const ['Quick OTP', 'Password'],
                            selectedIndex: _authMode,
                            onChanged: isBusy
                                ? null
                                : (index) {
                                    HapticFeedback.selectionClick();
                                    setState(() => _authMode = index);
                                  },
                          ),
                          const Gap(16),
                          if (_authMode == 0)
                            _buildOtpCard(
                              context,
                              isBusy: isBusy,
                              inkSecondary: inkSecondary,
                            )
                          else
                            _buildPasswordCard(
                              context,
                              isBusy: isBusy,
                              inkMuted: inkMuted,
                            ),
                          const Gap(20),
                          Row(
                            children: [
                              Expanded(child: Divider(color: hairline)),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(
                                  'or continue with',
                                  style: TextStyle(
                                    color: inkMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: hairline)),
                            ],
                          ),
                          const Gap(16),
                          GoogleContinueButton(
                            label: 'Continue with Google',
                            isLoading: _googleLoading,
                            onPressed: isBusy ? null : _continueWithGoogle,
                          ),
                          const Gap(14),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: isBusy
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      context.go('/auth/register');
                                    },
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              child: const Text(
                                'Create an account (Player or Turf Owner)',
                              ),
                            ),
                          ),
                          const Gap(28),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpCard(
    BuildContext context, {
    required bool isBusy,
    required Color inkSecondary,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthGlassCard(
          child: Form(
            key: _otpFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AuthTextField(
                  label: 'Mobile number or email',
                  hint: '98765 43210 or player@email.com',
                  controller: _otpIdentifierCtrl,
                  onChanged: _onOtpIdentifierChanged,
                  validator: _validateOtpIdentifier,
                  keyboardType: _looksLikePhone
                      ? TextInputType.phone
                      : TextInputType.emailAddress,
                  prefixIcon: _looksLikePhone
                      ? Icons.phone_iphone_rounded
                      : Icons.alternate_email_rounded,
                  prefixText: _looksLikePhone ? '+91 ' : null,
                  textInputAction: TextInputAction.done,
                  enabled: !isBusy,
                ),
                const Gap(10),
                Text(
                  'We will send a 6-digit verification code. New players are registered automatically after OTP verification.',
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
        const Gap(16),
        AuthGreenButton(
          label: 'Send OTP',
          isLoading: _otpLoading,
          onPressed: isBusy ? null : _sendOtp,
        ),
      ],
    );
  }

  Widget _buildPasswordCard(
    BuildContext context, {
    required bool isBusy,
    required Color inkMuted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthGlassCard(
          child: Form(
            key: _passwordFormKey,
            child: Column(
              children: [
                AuthTextField(
                  label: 'Email or mobile',
                  hint: 'player@team.com or 9000000003',
                  controller: _emailCtrl,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Email or mobile is required'
                      : null,
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.alternate_email_rounded,
                  enabled: !isBusy,
                ),
                const Gap(16),
                AuthTextField(
                  label: 'Password',
                  hint: 'Enter your password',
                  controller: _passwordCtrl,
                  validator: AppValidators.password,
                  obscureText: _obscurePassword,
                  prefixIcon: Icons.lock_outline_rounded,
                  enabled: !isBusy,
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
                const Gap(4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isBusy
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            context.push('/auth/forgot-password');
                          },
                    child: const Text('Forgot password?'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const Gap(16),
        AuthGreenButton(
          label: 'Sign In',
          isLoading: _passwordLoading,
          onPressed: isBusy ? null : _submitPassword,
        ),
      ],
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
            Expanded(
              child: Text(
                message,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.negative(context),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }
}

class _ModernAuthHeroHeader extends StatelessWidget {
  final Color accent;

  const _ModernAuthHeroHeader({required this.accent});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0E291E),
                    Color(0xFF081711),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: PitchWatermarkPainter(
                lineColor: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.primaryLight.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    gradient: const LinearGradient(
                      colors: [AppColors.primaryLight, Color(0xFF0D4E39)],
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12.5),
                    child: Image.asset(
                      'assets/images/splash-logo1.jpeg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => ColoredBox(
                        color: const Color(0xFF0C2018),
                        child: Center(
                          child: Icon(
                            Icons.sports_soccer_rounded,
                            size: 24,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const Gap(14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Solapur Turf',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: Color(0xFFF3F7F5),
                        ),
                      ),
                      Gap(3),
                      Text(
                        'Pitch booking across Solapur',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFA2B5AC),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppColors.primaryLight.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Text(
                    'Instant',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFBCE6D6),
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
