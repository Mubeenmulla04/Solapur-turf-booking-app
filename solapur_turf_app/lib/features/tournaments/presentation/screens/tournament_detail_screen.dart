import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/models/tournament_model.dart';
import '../../domain/entities/tournament.dart';
import '../../../teams/presentation/providers/team_provider.dart';
import '../../../teams/domain/entities/team.dart';
import '../widgets/tournament_bracket_view.dart';
import '../providers/tournament_matches_provider.dart';

// ── Providers ──

final _tournamentDetailProvider =
    FutureProvider.autoDispose.family<Tournament, String>(
  (ref, id) async {
    final dio = ref.watch(apiClientProvider);
    try {
      final res = await dio.get('/tournaments/$id');
      final body = res.data as Map<String, dynamic>;
      final j = (body['data'] as Map<String, dynamic>?) ?? body;
      return TournamentModel.fromJson(j);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  },
);

final _tournamentRegistrationsProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
  (ref, id) async {
    final dio = ref.watch(apiClientProvider);
    try {
      final res = await dio.get('/tournaments/$id/registrations');
      final raw = res.data is Map ? (res.data['data'] ?? []) : res.data;
      return (raw as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  },
);

class TournamentDetailScreen extends ConsumerStatefulWidget {
  final String tournamentId;
  const TournamentDetailScreen({super.key, required this.tournamentId});

  @override
  ConsumerState<TournamentDetailScreen> createState() =>
      _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends ConsumerState<TournamentDetailScreen> {
  Razorpay? _razorpay;
  String? _pendingOrderId;
  Team? _pendingTeam;
  Tournament? _pendingTournament;
  bool _isRegistering = false;

  Razorpay _ensureRazorpay() {
    return _razorpay ??= Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    final t = _pendingTournament;
    final team = _pendingTeam;
    final orderId = response.orderId ?? _pendingOrderId;
    if (!mounted || t == null || team == null || orderId == null) return;

    setState(() => _isRegistering = true);
    final dio = ref.read(apiClientProvider);
    try {
      await dio.post('/payments/verify', data: {
        'razorpayOrderId': orderId,
        'razorpayPaymentId': response.paymentId ?? '',
        'razorpaySignature': response.signature ?? '',
      });
      await dio.post('/tournaments/${t.tournamentId}/register', data: {
        'teamId': team.teamId,
        'paymentReference': orderId,
      });
      ref.invalidate(_tournamentDetailProvider(widget.tournamentId));
      ref.invalidate(_tournamentRegistrationsProvider(widget.tournamentId));
      ref.invalidate(tournamentsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Entry fee paid & team registered!'),
          backgroundColor: AppColors.success,
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.fromDioException(e).message),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      _pendingOrderId = null;
      _pendingTeam = null;
      _pendingTournament = null;
      if (mounted) setState(() => _isRegistering = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    _pendingOrderId = null;
    _pendingTeam = null;
    _pendingTournament = null;
    if (!mounted) return;
    setState(() => _isRegistering = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response.message ?? 'Payment cancelled or failed'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  void _onExternalWallet(ExternalWalletResponse response) {}

  @override
  Widget build(BuildContext context) {
    final tournamentId = widget.tournamentId;
    final tAsync = ref.watch(_tournamentDetailProvider(tournamentId));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
        backgroundColor: AppColors.backgroundLight,
        body: tAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => Scaffold(
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
            ),
            body: AppErrorWidget(
              message: e is Failure ? e.userMessage : e.toString(),
              onRetry: () => ref.invalidate(_tournamentDetailProvider(tournamentId)),
            ),
          ),
          data: (t) {
            final isUpcoming = t.status == TournamentStatus.upcoming;
            final spotsLeft = t.maxTeams - t.registeredTeams;

            return Stack(
              children: [
                NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    // ── Hero Banner (Collapsible) ──
                    SliverAppBar(
                      expandedHeight: 320,
                      pinned: true,
                      elevation: 0,
                      backgroundColor: AppColors.primaryDark,
                      iconTheme: const IconThemeData(color: Colors.white),
                      flexibleSpace: FlexibleSpaceBar(
                        background: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.primaryDark,
                                AppColors.primary.withValues(alpha: 0.8),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                right: -40,
                                top: 40,
                                child: Icon(Icons.emoji_events, size: 240, color: Colors.white.withValues(alpha: 0.05)),
                              ),
                              Positioned(
                                left: 24,
                                bottom: 100,
                                right: 24,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        t.status.label.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primaryDark,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                    ),
                                    const Gap(12),
                                    Text(
                                      t.name,
                                      style: const TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: -0.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      bottom: TabBar(
                        indicatorColor: Colors.white,
                        indicatorWeight: 3,
                        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
                        labelColor: Colors.white,
                        unselectedLabelColor: Colors.white.withValues(alpha: 0.6),
                        tabs: const [
                          Tab(text: 'INFO'),
                          Tab(text: 'BRACKET'),
                          Tab(text: 'TEAMS'),
                        ],
                      ),
                    ),
                  ],
                  body: TabBarView(
                    children: [
                      // 1. INFO TAB
                      _buildInfoTab(t, isUpcoming, spotsLeft),
                      
                      // 2. BRACKET TAB
                      ref.watch(tournamentMatchesProvider(tournamentId)).when(
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (e, __) => Center(child: Text('Error loading bracket: $e')),
                        data: (matches) => TournamentBracketView(
                          matches: matches,
                          onRefresh: () async => ref.invalidate(tournamentMatchesProvider(tournamentId)),
                        ),
                      ),

                      // 3. TEAMS TAB
                      _buildRegisteredTeamsTab(tournamentId),
                    ],
                  ),
                ),

                // ── Sticky Join Bottom Bar ──
                if (isUpcoming)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLight.withValues(alpha: 0.85),
                            border: const Border(top: BorderSide(color: AppColors.dividerLight, width: 0.5)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Team Entry Fee',
                                    style: TextStyle(fontSize: 12, color: AppColors.textSecondaryLight, fontWeight: FontWeight.w500),
                                  ),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        t.entryFee == 0 ? 'FREE' : AppFormatters.formatCurrency(t.entryFee),
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: t.entryFee == 0 ? AppColors.success : AppColors.textPrimaryLight,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              ElevatedButton(
                                onPressed: _isRegistering || spotsLeft <= 0
                                    ? null
                                    : () {
                                        HapticFeedback.mediumImpact();
                                        _showTeamPicker(context, ref, t);
                                      },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                                  backgroundColor: AppColors.primary,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: _isRegistering
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : Text(
                                        spotsLeft <= 0 ? 'Full' : 'Enter Team',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      ),
    );
  }

  Widget _buildRegisteredTeamsTab(String tournamentId) {
    final regsAsync = ref.watch(_tournamentRegistrationsProvider(tournamentId));
    return regsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorWidget(
        message: e is Failure ? e.userMessage : e.toString(),
        onRetry: () => ref.invalidate(_tournamentRegistrationsProvider(tournamentId)),
      ),
      data: (regs) {
        if (regs.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(_tournamentRegistrationsProvider(tournamentId)),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyStateWidget(
                  icon: Icons.groups_outlined,
                  title: 'No Teams Registered Yet',
                  subtitle: 'Be the first squad to enter this tournament!',
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(_tournamentRegistrationsProvider(tournamentId)),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
            itemCount: regs.length,
            separatorBuilder: (_, __) => const Gap(12),
            itemBuilder: (_, i) {
              final r = regs[i];
              final teamName = r['teamName']?.toString() ?? 'Team';
              final city = r['city']?.toString() ?? '';
              final sport = r['sportType']?.toString() ?? '';
              final paymentStatus = r['paymentStatus']?.toString() ?? 'PAID';
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.dividerLight),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(
                        teamName.isNotEmpty ? teamName[0].toUpperCase() : 'T',
                        style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const Gap(14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(teamName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          const Gap(2),
                          Text(
                            [if (city.isNotEmpty) city, if (sport.isNotEmpty) AppFormatters.toTitleCase(sport)]
                                .join(' • '),
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        paymentStatus,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.success),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildInfoTab(Tournament t, bool isUpcoming, int spotsLeft) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Prize Pool Block (Highlight)
          if (t.prizePool != null && t.prizePool! > 0)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.warning.withValues(alpha: 0.15),
                    AppColors.warning.withValues(alpha: 0.05),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.warning.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.military_tech, color: AppColors.warning, size: 32),
                  ),
                  const Gap(20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Grand Prize Pool',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimaryLight),
                      ),
                      Text(
                        AppFormatters.formatCurrency(t.prizePool!),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.warning,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
          
          if (t.prizePool != null && t.prizePool! > 0) const Gap(24),

          // Rules / Stats Box
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.dividerLight),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _StatWidget(icon: Icons.sports, label: 'Sport', value: AppFormatters.toTitleCase(t.sportType))),
                    Container(width: 1, height: 40, color: AppColors.dividerLight),
                    Expanded(child: _StatWidget(icon: Icons.hub, label: 'Format', value: AppFormatters.toTitleCase(t.format))),
                  ],
                ),
                const Gap(16),
                const Divider(color: AppColors.dividerLight, height: 1),
                const Gap(16),
                Row(
                  children: [
                    Expanded(child: _StatWidget(icon: Icons.calendar_today, label: 'Timeline', value: '${_formatDateStr(t.startDate)} - ${_formatDateStr(t.endDate)}')),
                    Container(width: 1, height: 40, color: AppColors.dividerLight),
                    Expanded(child: _StatWidget(icon: Icons.groups_2, label: 'Slots', value: isUpcoming ? '$spotsLeft left' : 'Full')),
                  ],
                ),
              ],
            ),
          ),

          const Gap(24),
          const Text('Venue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight)),
          const Gap(12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.dividerLight),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.location_on, color: AppColors.primary),
                ),
                const Gap(16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.turfName ?? 'Multiple Associated Venues',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
                      ),
                      const Gap(4),
                      const Text('Tap to view map', style: TextStyle(fontSize: 12, color: AppColors.primary, decoration: TextDecoration.underline)),
                    ],
                  ),
                )
              ],
            ),
          ),

          const Gap(32),
          if (t.description?.isNotEmpty == true) ...[
            const Text('Rules & Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight)),
            const Gap(12),
            Text(
              t.description!,
              style: const TextStyle(fontSize: 15, color: AppColors.textSecondaryLight, height: 1.6),
            ),
          ],
          const Gap(120),
        ],
      ),
    );
  }

  void _showTeamPicker(BuildContext context, WidgetRef ref, Tournament t) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose Your Team', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Gap(16),
            ref.watch(myTeamsProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, __) => Text('Error loading teams: $e'),
              data: (teams) => teams.isEmpty 
                ? const Text('You are not captain of any team')
                : Column(
                    children: teams.map((team) => ListTile(
                      leading: CircleAvatar(backgroundColor: AppColors.primary, child: const Icon(Icons.group, color: Colors.white)),
                      title: Text(team.teamName),
                      subtitle: Text('${team.members?.length ?? 0} members'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        Navigator.pop(context);
                        await _handleRegistration(context, ref, t, team);
                      },
                    )).toList(),
                  ),
            ),
            const Gap(32),
          ],
        ),
      ),
    );
  }

  Future<void> _handleRegistration(BuildContext context, WidgetRef ref, Tournament t, Team team) async {
    final dio = ref.read(apiClientProvider);
    setState(() => _isRegistering = true);
    try {
      if (t.entryFee > 0) {
        final orderRes = await dio.post('/payments/create-order', data: {
          'transactionType': 'TOURNAMENT_FEE',
          'amount': t.entryFee,
        });
        final body = orderRes.data as Map<String, dynamic>;
        final orderData = (body['data'] as Map<String, dynamic>?) ?? body;
        final orderId = (orderData['id'] ?? '').toString();
        if (orderId.isEmpty) {
          throw Exception('Could not initiate entry fee payment');
        }
        _pendingOrderId = orderId;
        _pendingTeam = team;
        _pendingTournament = t;
        _ensureRazorpay().open({
          'key': AppConstants.razorpayKeyId,
          'amount': (t.entryFee * 100).round(),
          'name': AppConstants.razorpayAppName,
          'description': 'Entry fee for ${t.name}',
          'order_id': orderId,
          'currency': AppConstants.razorpayCurrency,
        });
        return;
      }

      await dio.post('/tournaments/${t.tournamentId}/register', data: {
        'teamId': team.teamId,
      });
      ref.invalidate(_tournamentDetailProvider(widget.tournamentId));
      ref.invalidate(_tournamentRegistrationsProvider(widget.tournamentId));
      ref.invalidate(tournamentsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registration successful! 🎉'), backgroundColor: AppColors.success),
      );
    } on DioException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Registration failed: ${AppException.fromDioException(e).message}'),
          backgroundColor: AppColors.error,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Registration failed: $e'), backgroundColor: AppColors.error),
      );
    } finally {
      if (_pendingOrderId == null && mounted) {
        setState(() => _isRegistering = false);
      }
    }
  }

  String _formatDateStr(String d) {
    try {
      return DateFormat('MMM d').format(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }
}

class _StatWidget extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatWidget({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primary, size: 24),
        const Gap(8),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight, fontWeight: FontWeight.w500),
        ),
        const Gap(2),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimaryLight),
        ),
      ],
    );
  }
}
