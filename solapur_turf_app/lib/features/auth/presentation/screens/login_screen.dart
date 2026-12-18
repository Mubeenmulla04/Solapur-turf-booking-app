import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gap/gap.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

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
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    await ref.read(authNotifierProvider.notifier).login(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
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

    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState.isLoading;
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
                          const Gap(24),

                          // ── Brand mark ───────────────────────────────
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface(context),
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.card),
                                  border: Border.all(color: hairline),
                                ),
                                child: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.control),
                                  child: Image.asset(
                                    'assets/images/splash-logo1.jpeg',
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: Icon(
                                        Icons.sports_soccer_rounded,
                                        size: 20,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const Gap(12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Solapur Turf',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500,
                                      color: inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Pitch booking across Solapur',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const Gap(32),

                          // ── Headline ─────────────────────────────────
                          Text(
                            'Sign in',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w500,
                              height: 1.15,
                              color: inkPrimary,
                            ),
                          ),
                          const Gap(8),
                          Text(
                            'Book turf slots, manage teams, and join local tournaments',
                            style: TextStyle(
                              fontSize: 15,
                              color: inkSecondary,
                              height: 1.45,
                            ),
                          ),
                          const Gap(24),

                          // ── Form Card ────────────────────────────────
                          AuthGlassCard(
                            child: Form(
                              key: _formKey,
                              child: Column(
                                children: [
                                  AuthTextField(
                                    label: 'Email or phone',
                                    hint: 'player@team.com',
                                    controller: _emailCtrl,
                                    validator: (v) => v == null || v.isEmpty
                                        ? 'Email or phone is required'
                                        : null,
                                    keyboardType: TextInputType.emailAddress,
                                    prefixIcon: Icons.alternate_email_rounded,
                                    enabled: !isLoading,
                                  ),
                                  const Gap(16),
                                  AuthTextField(
                                    label: 'Password',
                                    hint: 'Enter your password',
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
                                  const Gap(4),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: isLoading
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

                          const Gap(20),

                          // ── Primary CTA ──────────────────────────────
                          AuthGreenButton(
                            label: 'Sign In',
                            isLoading: isLoading,
                            onPressed: isLoading ? null : _submit,
                          ),

                          const Gap(24),

                          Row(
                            children: [
                              Expanded(child: Divider(color: hairline)),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  'or',
                                  style: TextStyle(
                                    color: inkMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: hairline)),
                            ],
                          ),
                          const Gap(16),

                          // ── Register Link ────────────────────────────
                          OutlinedButton(
                            onPressed: isLoading
                                ? null
                                : () {
                                    HapticFeedback.selectionClick();
                                    context.go('/auth/register');
                                  },
                            child: const Text('Create an account'),
                          ),
                          const Gap(24),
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
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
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
