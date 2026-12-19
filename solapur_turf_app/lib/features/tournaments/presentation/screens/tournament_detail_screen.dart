import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../teams/domain/entities/team.dart';
import '../../../teams/presentation/providers/team_provider.dart';
import '../../data/models/tournament_model.dart';
import '../../domain/entities/tournament.dart';
import '../providers/tournament_matches_provider.dart';
import '../widgets/tournament_bracket_view.dart';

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

class _TournamentDetailScreenState
    extends ConsumerState<TournamentDetailScreen> {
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
        SnackBar(
          content: const Text('Entry fee paid and team registered'),
          backgroundColor: AppColors.positive(context),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.fromDioException(e).message),
          backgroundColor: AppColors.negative(context),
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
        backgroundColor: AppColors.negative(context),
      ),
    );
  }

  void _onExternalWallet(ExternalWalletResponse response) {}

  @override
  Widget build(BuildContext context) {
    final tournamentId = widget.tournamentId;
    final tAsync = ref.watch(_tournamentDetailProvider(tournamentId));
    final accent = AppColors.accent(context);
    final canvas = AppColors.canvas(context);
    final cardSurface = AppColors.cardSurface(context);
    final hairline = AppColors.hairline(context);
    final isDark = AppColors.isDark(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: canvas,
          body: tAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
            ),
            error: (e, _) => Scaffold(
              appBar: AppBar(backgroundColor: Colors.transparent),
              body: AppErrorWidget(
                message: e is Failure ? e.userMessage : e.toString(),
                onRetry: () =>
                    ref.invalidate(_tournamentDetailProvider(tournamentId)),
              ),
            ),
            data: (t) {
              final isUpcoming = t.status == TournamentStatus.upcoming;
              final spotsLeft = t.maxTeams - t.registeredTeams;
              final heroBg = isDark
                  ? AppColors.surfaceVariantDark
                  : AppColors.textPrimaryLight;

              return Stack(
                children: [
                  NestedScrollView(
                    headerSliverBuilder: (context, innerBoxIsScrolled) => [
                      SliverAppBar(
                        expandedHeight: 240,
                        pinned: true,
                        elevation: 0,
                        backgroundColor: heroBg,
                        foregroundColor: Colors.white,
                        iconTheme: const IconThemeData(color: Colors.white),
                        flexibleSpace: FlexibleSpaceBar(
                          background: Container(
                            color: heroBg,
                            padding: const EdgeInsets.fromLTRB(24, 64, 24, 64),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.tag),
                                  ),
                                  child: Text(
                                    t.status.label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const Gap(8),
                                Text(
                                  t.name,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                        bottom: TabBar(
                          indicatorColor: AppColors.primaryLight,
                          indicatorWeight: 2,
                          labelStyle: const TextStyle(
                              fontWeight: FontWeight.w500, fontSize: 13),
                          unselectedLabelStyle: const TextStyle(
                              fontWeight: FontWeight.w400, fontSize: 13),
                          labelColor: Colors.white,
                          unselectedLabelColor:
                              Colors.white.withValues(alpha: 0.65),
                          tabs: const [
                            Tab(text: 'Info'),
                            Tab(text: 'Bracket'),
                            Tab(text: 'Teams'),
                          ],
                        ),
                      ),
                    ],
                    body: TabBarView(
                      children: [
                        _buildInfoTab(t, isUpcoming, spotsLeft),
                        ref
                            .watch(tournamentMatchesProvider(tournamentId))
                            .when(
                              loading: () => Center(
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.5, color: accent),
                              ),
                              error: (e, __) => Center(
                                  child: Text('Error loading bracket: $e')),
                              data: (matches) => TournamentBracketView(
                                matches: matches,
                                onRefresh: () async => ref.invalidate(
                                    tournamentMatchesProvider(tournamentId)),
                              ),
                            ),
                        _buildRegisteredTeamsTab(tournamentId),
                      ],
                    ),
                  ),

                  if (isUpcoming)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          border: Border(top: BorderSide(color: hairline)),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Team entry fee',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.inkSecondary(context),
                                    ),
                                  ),
                                  Text(
                                    t.entryFee == 0
                                        ? 'Free'
                                        : AppFormatters.formatCurrency(
                                            t.entryFee),
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: kTabularNums,
                                      color: t.entryFee == 0
                                          ? AppColors.positive(context)
                                          : AppColors.inkPrimary(context),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(
                                width: 156,
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: _isRegistering || spotsLeft <= 0
                                      ? null
                                      : () {
                                          HapticFeedback.mediumImpact();
                                          _showTeamPicker(context, ref, t);
                                        },
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(156, 48),
                                  ),
                                  child: _isRegistering
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2),
                                        )
                                      : Text(spotsLeft <= 0
                                          ? 'Full'
                                          : 'Enter Team'),
                                ),
                              ),
                            ],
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
    final accent = AppColors.accent(context);
    final pos = AppColors.positive(context);

    return regsAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
      ),
      error: (e, _) => AppErrorWidget(
        message: e is Failure ? e.userMessage : e.toString(),
        onRetry: () =>
            ref.invalidate(_tournamentRegistrationsProvider(tournamentId)),
      ),
      data: (regs) {
        if (regs.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(_tournamentRegistrationsProvider(tournamentId)),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyStateWidget(
                  icon: Icons.groups_outlined,
                  title: 'No teams registered',
                  subtitle: 'Registered squads will appear here.',
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(_tournamentRegistrationsProvider(tournamentId)),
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
                  color: AppColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: AppColors.hairline(context)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.accentSoft(context),
                      child: Text(
                        teamName.isNotEmpty ? teamName[0].toUpperCase() : 'T',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            teamName,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                              color: AppColors.inkPrimary(context),
                            ),
                          ),
                          const Gap(4),
                          Text(
                            [
                              if (city.isNotEmpty) city,
                              if (sport.isNotEmpty)
                                AppFormatters.toTitleCase(sport),
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusChip(label: paymentStatus, color: pos),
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
    final hairline = AppColors.hairline(context);
    final cardSurface = AppColors.cardSurface(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (t.prizePool != null && t.prizePool! > 0) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardSurface,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    child: const Icon(Icons.military_tech_outlined,
                        color: AppColors.warning, size: 22),
                  ),
                  const Gap(16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prize pool',
                        style: TextStyle(fontSize: 12, color: inkSecondary),
                      ),
                      const Gap(4),
                      Text(
                        AppFormatters.formatCurrency(t.prizePool!),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          fontFeatures: kTabularNums,
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(20),
          ],

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: hairline),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _StatWidget(
                        icon: Icons.sports_soccer_outlined,
                        label: 'Sport',
                        value: AppFormatters.toTitleCase(t.sportType),
                      ),
                    ),
                    Container(width: 1, height: 36, color: hairline),
                    Expanded(
                      child: _StatWidget(
                        icon: Icons.account_tree_outlined,
                        label: 'Format',
                        value: AppFormatters.toTitleCase(t.format),
                      ),
                    ),
                  ],
                ),
                const Gap(12),
                Divider(color: hairline, height: 1),
                const Gap(12),
                Row(
                  children: [
                    Expanded(
                      child: _StatWidget(
                        icon: Icons.calendar_today_outlined,
                        label: 'Timeline',
                        value:
                            '${_formatDateStr(t.startDate)} - ${_formatDateStr(t.endDate)}',
                      ),
                    ),
                    Container(width: 1, height: 36, color: hairline),
                    Expanded(
                      child: _StatWidget(
                        icon: Icons.groups_outlined,
                        label: 'Slots',
                        value: isUpcoming ? '$spotsLeft left' : 'Full',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const Gap(24),
          Text(
            'Venue',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: inkPrimary,
            ),
          ),
          const Gap(12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: hairline),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                  child:
                      Icon(Icons.location_on_outlined, size: 18, color: accent),
                ),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.turfName ?? 'Multiple associated venues',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: inkPrimary,
                        ),
                      ),
                      const Gap(4),
                      Text(
                        'Solapur district',
                        style: TextStyle(fontSize: 12, color: inkSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (t.description?.isNotEmpty == true) ...[
            const Gap(24),
            Text(
              'Rules and details',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: inkPrimary,
              ),
            ),
            const Gap(8),
            Text(
              t.description!,
              style: TextStyle(
                fontSize: 14,
                color: inkSecondary,
                height: 1.5,
              ),
            ),
          ],
          const Gap(112),
        ],
      ),
    );
  }

  void _showTeamPicker(BuildContext context, WidgetRef ref, Tournament t) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.canvas(ctx),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.panel),
          ),
          border: Border(top: BorderSide(color: AppColors.hairline(ctx))),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose your team',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: AppColors.inkPrimary(ctx),
              ),
            ),
            const Gap(16),
            ref.watch(myTeamsProvider).when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, __) => Text('Error loading teams: $e'),
                  data: (teams) => teams.isEmpty
                      ? const Text('You are not captain of any team')
                      : Column(
                          children: teams
                              .map((team) => ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          AppColors.accentSoft(ctx),
                                      child: Icon(Icons.group_outlined,
                                          size: 18,
                                          color: AppColors.accent(ctx)),
                                    ),
                                    title: Text(team.teamName),
                                    subtitle: Text(
                                        '${team.members?.length ?? 0} members'),
                                    trailing:
                                        const Icon(Icons.chevron_right_rounded),
                                    onTap: () async {
                                      Navigator.pop(ctx);
                                      await _handleRegistration(
                                          context, ref, t, team);
                                    },
                                  ))
                              .toList(),
                        ),
                ),
            const Gap(24),
          ],
        ),
      ),
    );
  }

  Future<void> _handleRegistration(
    BuildContext context,
    WidgetRef ref,
    Tournament t,
    Team team,
  ) async {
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
        SnackBar(
          content: const Text('Registration completed'),
          backgroundColor: AppColors.positive(context),
        ),
      );
    } on DioException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Registration failed: ${AppException.fromDioException(e).message}'),
          backgroundColor: AppColors.negative(context),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Registration failed: $e'),
          backgroundColor: AppColors.negative(context),
        ),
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

  const _StatWidget({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppColors.accent(context), size: 20),
        const Gap(8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.inkSecondary(context),
          ),
        ),
        const Gap(4),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            fontFeatures: kTabularNums,
            color: AppColors.inkPrimary(context),
          ),
        ),
      ],
    );
  }
}
