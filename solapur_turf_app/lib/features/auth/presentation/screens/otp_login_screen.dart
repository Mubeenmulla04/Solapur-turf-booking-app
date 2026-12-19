import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:pinput/pinput.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../domain/entities/user.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';

class OtpAuthFlowArgs {
  final String identifier;
  final OtpChallenge? challenge;
  final AuthResponse? completionChallenge;

  const OtpAuthFlowArgs({
    required this.identifier,
    this.challenge,
    this.completionChallenge,
  });
}

class OtpLoginScreen extends ConsumerStatefulWidget {
  final OtpAuthFlowArgs args;

  const OtpLoginScreen({super.key, required this.args});

  @override
  ConsumerState<OtpLoginScreen> createState() => _OtpLoginScreenState();
}

class _OtpLoginScreenState extends ConsumerState<OtpLoginScreen> {
  final _otpCtrl = TextEditingController();
  final _profileFormKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  late OtpChallenge? _challenge;
  AuthResponse? _completionChallenge;
  bool _submitting = false;
  bool _resending = false;
  int _resendSeconds = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _challenge = widget.args.challenge;
    _completionChallenge = widget.args.completionChallenge;

    if (_completionChallenge != null) {
      _prefillProfileFields(_completionChallenge!);
    } else {
      _resendSeconds = _challenge?.resendCooldownSeconds ?? 30;
      _startTimer();
    }
  }

  void _prefillProfileFields(AuthResponse resp) {
    if (resp.prefilledName != null && resp.prefilledName!.isNotEmpty) {
      _nameCtrl.text = resp.prefilledName!;
    }
    if (resp.prefilledEmail != null && resp.prefilledEmail!.isNotEmpty) {
      _emailCtrl.text = resp.prefilledEmail!;
    }
    if (resp.verifiedChannel == 'PHONE' && resp.verifiedIdentifier != null) {
      _phoneCtrl.text = resp.verifiedIdentifier!;
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_resendSeconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    final otp = _otpCtrl.text.trim();
    if (otp.length != 6) {
      _showSnack('Enter all 6 digits of your verification code', isError: true);
      return;
    }

    setState(() => _submitting = true);
    final result = await ref.read(authNotifierProvider.notifier).verifyAuthOtp(
          identifier: widget.args.identifier,
          otp: otp,
        );
    if (!mounted) return;
    setState(() => _submitting = false);

    result.fold(
      (failure) {
        HapticFeedback.vibrate();
        _showSnack(failure.userMessage, isError: true);
      },
      (response) {
        HapticFeedback.heavyImpact();
        if (response.needsProfileCompletion) {
          _timer?.cancel();
          setState(() {
            _completionChallenge = response;
            _prefillProfileFields(response);
          });
        } else if (response.user != null) {
          _navigateToHome(response.user!);
        }
      },
    );
  }

  Future<void> _resendOtp() async {
    if (_resendSeconds > 0 || _resending) return;
    setState(() => _resending = true);
    final result = await ref
        .read(authNotifierProvider.notifier)
        .requestAuthOtp(identifier: widget.args.identifier);
    if (!mounted) return;
    setState(() => _resending = false);

    result.fold(
      (failure) => _showSnack(failure.userMessage, isError: true),
      (nextChallenge) {
        _otpCtrl.clear();
        setState(() {
          _challenge = nextChallenge;
          _resendSeconds = nextChallenge.resendCooldownSeconds;
        });
        _startTimer();
        _showSnack(nextChallenge.message, isError: false);
      },
    );
  }

  Future<void> _completeProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;
    final token = _completionChallenge?.signupToken;
    if (token == null || token.isEmpty) {
      _showSnack('Verification session expired. Please try again.', isError: true);
      return;
    }

    final channel = _completionChallenge?.verifiedChannel ?? 'EMAIL';
    setState(() => _submitting = true);

    final result = await ref
        .read(authNotifierProvider.notifier)
        .completeSocialOrOtpSignup(
          signupToken: token,
          fullName: _nameCtrl.text.trim(),
          email: channel == 'PHONE' ? _emailCtrl.text.trim() : null,
          phone: channel == 'PHONE' ? null : _phoneCtrl.text.trim(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);

    result.fold(
      (failure) {
        HapticFeedback.vibrate();
        _showSnack(failure.userMessage, isError: true);
      },
      (response) {
        HapticFeedback.heavyImpact();
        if (response.user != null) {
          _navigateToHome(response.user!);
        }
      },
    );
  }

  void _navigateToHome(User user) {
    final route = switch (user.role) {
      UserRole.owner => '/owner/dashboard',
      UserRole.admin => '/admin/dashboard',
      UserRole.user => '/user/dashboard',
    };
    context.go(route);
  }

  void _showSnack(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? AppColors.negative(context) : AppColors.accent(context),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isProfileStep = _completionChallenge != null;
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    final defaultPinTheme = PinTheme(
      height: 52,
      width: 46,
      decoration: BoxDecoration(
        color: AppColors.raised(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline, width: 1.2),
      ),
      textStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        fontFeatures: kTabularNums,
        color: inkPrimary,
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyWith(
      decoration: defaultPinTheme.decoration?.copyWith(
        color: AppColors.cardSurface(context),
        border: Border.all(color: accent, width: 1.8),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/auth/login');
              }
            },
          ),
          title: Text(isProfileStep ? 'Complete profile' : 'OTP Verification'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: isProfileStep
                ? _buildProfileCompletionStep(
                    context,
                    accent: accent,
                    inkPrimary: inkPrimary,
                    inkSecondary: inkSecondary,
                  )
                : _buildOtpStep(
                    context,
                    accent: accent,
                    inkPrimary: inkPrimary,
                    inkSecondary: inkSecondary,
                    defaultPinTheme: defaultPinTheme,
                    focusedPinTheme: focusedPinTheme,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildOtpStep(
    BuildContext context, {
    required Color accent,
    required Color inkPrimary,
    required Color inkSecondary,
    required PinTheme defaultPinTheme,
    required PinTheme focusedPinTheme,
  }) {
    final challenge = _challenge;
    final maskedTarget = challenge?.maskedTarget.isNotEmpty == true
        ? challenge!.maskedTarget
        : widget.args.identifier;
    final devOtp = challenge?.devOtpHint;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.accentSoft(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            challenge?.channel == 'PHONE'
                ? Icons.sms_outlined
                : Icons.mark_email_read_outlined,
            color: accent,
            size: 28,
          ),
        ),
        const Gap(20),
        Text(
          'Enter verification code',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: inkPrimary,
          ),
        ),
        const Gap(8),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              'Sent 6-digit code to $maskedTarget',
              style: TextStyle(fontSize: 14, color: inkSecondary),
            ),
            InkWell(
              onTap: () => context.pop(),
              child: Text(
                'Change',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        if (devOtp != null && devOtp.isNotEmpty) ...[
          const Gap(16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.secondary.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.developer_mode_rounded,
                  size: 18,
                  color: AppColors.secondary,
                ),
                const Gap(10),
                Expanded(
                  child: Text(
                    'Local Dev OTP: $devOtp',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF7C3F00),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _otpCtrl.text = devOtp;
                  },
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: const Text('Autofill'),
                ),
              ],
            ),
          ),
        ],
        const Gap(28),
        Center(
          child: Pinput(
            controller: _otpCtrl,
            length: 6,
            enabled: !_submitting,
            defaultPinTheme: defaultPinTheme,
            focusedPinTheme: focusedPinTheme,
            onCompleted: (_) => _verifyOtp(),
          ),
        ),
        const Gap(28),
        AuthGreenButton(
          label: 'Verify & Continue',
          isLoading: _submitting,
          onPressed: _submitting ? null : _verifyOtp,
        ),
        const Gap(20),
        Center(
          child: _resendSeconds > 0
              ? Text(
                  'Resend code in ${_resendSeconds}s',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: inkSecondary,
                    fontFeatures: kTabularNums,
                  ),
                )
              : TextButton.icon(
                  onPressed: _resending ? null : _resendOtp,
                  icon: Icon(Icons.refresh_rounded, size: 17, color: accent),
                  label: Text(
                    _resending ? 'Sending…' : 'Resend OTP',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildProfileCompletionStep(
    BuildContext context, {
    required Color accent,
    required Color inkPrimary,
    required Color inkSecondary,
  }) {
    final challenge = _completionChallenge!;
    final verifiedChannel = challenge.verifiedChannel ?? 'EMAIL';
    final verifiedId = challenge.verifiedIdentifier ?? widget.args.identifier;

    return Form(
      key: _profileFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_rounded, size: 16, color: accent),
                  const Gap(6),
                  Flexible(
                    child: Text(
                      verifiedChannel == 'GOOGLE'
                          ? 'Google verified • $verifiedId'
                          : 'Verified • $verifiedId',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Gap(18),
          Text(
            'One last step',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: inkPrimary,
            ),
          ),
          const Gap(8),
          Text(
            'Add your player name and contact so turf venues can share booking passes & receipts.',
            style: TextStyle(fontSize: 14, color: inkSecondary, height: 1.45),
          ),
          const Gap(24),
          AuthGlassCard(
            child: Column(
              children: [
                AuthTextField(
                  label: 'Full name',
                  hint: 'Aarav Patil',
                  controller: _nameCtrl,
                  validator: (v) =>
                      AppValidators.required(v, fieldName: 'Full name'),
                  prefixIcon: Icons.person_outline_rounded,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.words,
                ),
                const Gap(16),
                if (verifiedChannel == 'PHONE')
                  AuthTextField(
                    label: 'Email address',
                    hint: 'player@team.com',
                    controller: _emailCtrl,
                    validator: AppValidators.email,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.alternate_email_rounded,
                    enabled: !_submitting,
                  )
                else
                  AuthTextField(
                    label: 'Mobile number',
                    hint: '98765 43210',
                    controller: _phoneCtrl,
                    validator: AppValidators.phone,
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_outlined,
                    prefixText: '+91 ',
                    enabled: !_submitting,
                  ),
              ],
            ),
          ),
          const Gap(24),
          AuthGreenButton(
            label: 'Finish & Start Playing',
            isLoading: _submitting,
            onPressed: _submitting ? null : _completeProfile,
          ),
        ],
      ),
    );
  }
}
