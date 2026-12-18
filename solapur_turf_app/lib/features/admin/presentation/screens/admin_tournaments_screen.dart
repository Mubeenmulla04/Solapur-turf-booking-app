import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';

final _adminTournamentsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final res = await dio.get('/tournaments', queryParameters: {'limit': 50});
    final list = (res.data is Map ? res.data['data'] : res.data) as List;
    return list.cast<Map<String, dynamic>>();
  } on DioException catch (e) {
    throw AppException.fromDioException(e);
  }
});

class AdminTournamentsScreen extends ConsumerWidget {
  const AdminTournamentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tAsync = ref.watch(_adminTournamentsProvider);
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        body: SafeArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverAppBar(
                backgroundColor: AppColors.canvas(context),
                elevation: 0,
                scrolledUnderElevation: 0,
                pinned: true,
                expandedHeight: 104,
                iconTheme:
                    IconThemeData(color: AppColors.inkPrimary(context)),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: EdgeInsetsDirectional.only(
                    start: canPop ? 56 : 20,
                    end: 20,
                    bottom: 16,
                  ),
                  title: Text(
                    'Event Management',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: AppColors.inkPrimary(context),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: IconButton(
                      tooltip: 'Refresh tournaments',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface(context),
                        side: BorderSide(color: AppColors.hairline(context)),
                      ),
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: AppColors.accent(context),
                      ),
                      onPressed: () =>
                          ref.invalidate(_adminTournamentsProvider),
                    ),
                  ),
                ],
              ),
            ],
            body: tAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                    color: AppColors.accent(context)),
              ),
              error: (e, _) => AppErrorWidget(
                message: e is Failure ? e.userMessage : e.toString(),
                onRetry: () => ref.invalidate(_adminTournamentsProvider),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyStateWidget(
                      icon: Icons.emoji_events_outlined,
                      title: 'No tournaments found',
                      subtitle:
                          'Tournaments created by admins and owners appear here.',
                    )
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(_adminTournamentsProvider),
                      color: AppColors.accent(context),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Gap(12),
                        itemBuilder: (context, i) =>
                            _AdminTournamentTile(j: list[i]),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminTournamentTile extends StatelessWidget {
  final Map<String, dynamic> j;
  const _AdminTournamentTile({required this.j});

  @override
  Widget build(BuildContext context) {
    final name = j['name'] as String? ?? '';
    final sport =
        j['sport_type'] as String? ?? j['sportType'] as String? ?? '';
    final status = j['tournamentStatus'] as String? ??
        j['tournament_status'] as String? ??
        j['status'] as String? ??
        'UPCOMING';
    final fee = double.tryParse((j['entryFeePerTeam'] ??
                j['entry_fee_per_team'] ??
                j['entry_fee'] ??
                j['entryFee'] ??
                0)
            .toString()) ??
        0;
    final registered =
        (j['registered_teams'] as int?) ?? (j['registeredTeams'] as int?) ?? 0;
    final max = (j['max_teams'] as int?) ?? (j['maxTeams'] as int?) ?? 0;
    final start =
        j['start_date'] as String? ?? j['startDate'] as String? ?? '';

    final statusColor = status.toUpperCase() == 'UPCOMING'
        ? AppColors.accent(context)
        : status.toUpperCase() == 'ONGOING'
            ? AppColors.warning
            : AppColors.inkMuted(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.raised(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: AppColors.hairline(context)),
                  ),
                  child: const Icon(
                    Icons.emoji_events_outlined,
                    size: 18,
                    color: AppColors.warning,
                  ),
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
                          fontSize: 15,
                          color: AppColors.inkPrimary(context),
                        ),
                      ),
                      const Gap(2),
                      Text(
                        AppFormatters.toTitleCase(sport),
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  label: AppFormatters.toTitleCase(status),
                  color: statusColor,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.hairline(context)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _DataRow(
                        Icons.calendar_today_outlined,
                        'Start date',
                        _fmt(start),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 32,
                      color: AppColors.hairline(context),
                    ),
                    const Gap(16),
                    Expanded(
                      child: _DataRow(
                        Icons.payments_outlined,
                        'Entry fee',
                        AppFormatters.formatCurrency(fee),
                      ),
                    ),
                  ],
                ),
                const Gap(16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.raised(context),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: AppColors.hairline(context)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 18,
                        color: AppColors.accent(context),
                      ),
                      const Gap(12),
                      Text(
                        'Team capacity',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.inkSecondary(context),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$registered / $max',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkPrimary(context),
                          fontFeatures: kTabularNums,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(String d) {
    try {
      return AppFormatters.formatDate(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }
}

class _DataRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DataRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.inkMuted(context)),
            const Gap(6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.inkSecondary(context),
              ),
            ),
          ],
        ),
        const Gap(4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.inkPrimary(context),
            fontFeatures: kTabularNums,
          ),
        ),
      ],
    );
  }
}
