import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../reviews/presentation/widgets/review_list_widget.dart';
import '../../domain/entities/turf_listing.dart';
import '../providers/turf_provider.dart';

class TurfDetailScreen extends ConsumerStatefulWidget {
  final String turfId;
  const TurfDetailScreen({super.key, required this.turfId});

  @override
  ConsumerState<TurfDetailScreen> createState() => _TurfDetailScreenState();
}

class _TurfDetailScreenState extends ConsumerState<TurfDetailScreen> {
  bool _isFavorite = false;

  @override
  Widget build(BuildContext context) {
    final turfAsync = ref.watch(turfDetailProvider(widget.turfId));
    final canvas = AppColors.canvas(context);
    final cardSurface = AppColors.cardSurface(context);
    final accent = AppColors.accent(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);
    final hairline = AppColors.hairline(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: canvas,
        body: turfAsync.when(
          loading: () => const AppLoadingIndicator(message: 'Loading venue'),
          error: (e, _) => Scaffold(
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: AppErrorWidget(
              message: e is Failure ? e.userMessage : e.toString(),
              onRetry: () => ref.invalidate(turfDetailProvider(widget.turfId)),
            ),
          ),
          data: (turf) => Stack(
            children: [
              CustomScrollView(
                slivers: [
                  // ── Hero Image App Bar ────────────────────────────────────
                  SliverAppBar(
                    expandedHeight: 280,
                    pinned: true,
                    backgroundColor: cardSurface,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    leading: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardSurface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: hairline),
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: inkPrimary,
                            size: 18,
                          ),
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/user/dashboard');
                            }
                          },
                        ),
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          turf.imageUrls?.isNotEmpty == true
                              ? CachedNetworkImage(
                                  imageUrl: turf.imageUrls!.first,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      _buildPlaceholder(),
                                )
                              : _buildPlaceholder(),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            height: 96,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    canvas,
                                    canvas.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    actions: [
                      Container(
                        margin: const EdgeInsets.all(8),
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            _isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: _isFavorite
                                ? AppColors.errorDark
                                : Colors.white,
                            size: 18,
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            setState(() => _isFavorite = !_isFavorite);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _isFavorite
                                      ? 'Saved to favorites for this session'
                                      : 'Removed from favorites',
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(
                            top: 8, bottom: 8, right: 16),
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.share_outlined,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: () {
                            SharePlus.instance.share(
                              ShareParams(
                                text:
                                    'Check out ${turf.turfName} on Solapur Turf.\nhttps://solapurturf.app/turf/${turf.turfId}',
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),

                  // ── Title & Location Block ────────────────────────────────
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  turf.turfName,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w500,
                                    height: 1.15,
                                    color: inkPrimary,
                                  ),
                                ),
                              ),
                              const Gap(12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.12),
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.tag),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: AppColors.warning, size: 16),
                                    const Gap(4),
                                    Text(
                                      turf.ratingAverage.toStringAsFixed(1),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13,
                                        fontFeatures: kTabularNums,
                                        color: inkPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Gap(8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.location_on_outlined,
                                  color: accent, size: 16),
                              const Gap(8),
                              Expanded(
                                child: Text(
                                  '${turf.address}, ${turf.city}, ${turf.state} - ${turf.pincode}',
                                  style: TextStyle(
                                    color: inkSecondary,
                                    fontSize: 14,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Gap(16),

                          // Sport Badges
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.accentSoft(context),
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.tag),
                                ),
                                child: Text(
                                  turf.sportType.label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: accent,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const Gap(8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.raised(context),
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.tag),
                                  border: Border.all(color: hairline),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.grass_rounded,
                                        size: 14, color: inkSecondary),
                                    const Gap(4),
                                    Text(
                                      AppFormatters.toTitleCase(
                                          turf.surfaceType.name),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        color: inkSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const Gap(32),

                          // Amenities
                          if (turf.amenities?.isNotEmpty == true) ...[
                            Text(
                              'Amenities',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: inkPrimary,
                              ),
                            ),
                            const Gap(12),
                            SizedBox(
                              height: 76,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: turf.amenities!.length,
                                separatorBuilder: (_, __) => const Gap(16),
                                itemBuilder: (context, index) =>
                                    _buildAmenityIcon(
                                        context, turf.amenities![index]),
                              ),
                            ),
                            const Gap(32),
                          ],

                          // About
                          if (turf.description?.isNotEmpty == true) ...[
                            Text(
                              'About this turf',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: inkPrimary,
                              ),
                            ),
                            const Gap(8),
                            _ExpandableDescription(text: turf.description!),
                            const Gap(32),
                          ],

                          // Pricing Table
                          Text(
                            'Pricing',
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
                            child: Column(
                              children: [
                                _PriceRow(
                                  title: 'Standard hourly rate',
                                  amount: turf.hourlyRate,
                                ),
                                if (turf.peakHourRate != null) ...[
                                  const Gap(12),
                                  Divider(color: hairline),
                                  const Gap(12),
                                  _PriceRow(
                                    title: 'Peak hourly rate',
                                    amount: turf.peakHourRate!,
                                    isPeak: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Gap(32),

                          // Reviews
                          ReviewListWidget(turfId: turf.turfId),
                          const Gap(128),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // ── Bottom Booking Bar ────────────────────────────────────────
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
                              'Starting at',
                              style: TextStyle(
                                fontSize: 12,
                                color: inkSecondary,
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  AppFormatters.formatCurrency(turf.hourlyRate),
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: kTabularNums,
                                    color: inkPrimary,
                                  ),
                                ),
                                const Gap(4),
                                Text(
                                  '/ hr',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        SizedBox(
                          width: 160,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () =>
                                context.push('/user/book/${widget.turfId}'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(160, 48),
                            ),
                            child: const Text('Book Now'),
                          ),
                        ),
                      ],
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

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.backgroundDark,
      child: const Center(
        child: Icon(Icons.sports_soccer_rounded,
            size: 64, color: Colors.white24),
      ),
    );
  }

  Widget _buildAmenityIcon(BuildContext context, String amenity) {
    final label = amenity.toLowerCase();
    final IconData icon;
    if (label.contains('park')) {
      icon = Icons.local_parking_outlined;
    } else if (label.contains('wash') || label.contains('rest')) {
      icon = Icons.wc_rounded;
    } else if (label.contains('water')) {
      icon = Icons.water_drop_outlined;
    } else if (label.contains('light') || label.contains('flood')) {
      icon = Icons.lightbulb_outline_rounded;
    } else if (label.contains('change') || label.contains('room')) {
      icon = Icons.checkroom_outlined;
    } else if (label.contains('bib')) {
      icon = Icons.dry_cleaning_outlined;
    } else {
      icon = Icons.check_circle_outline_rounded;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.cardSurface(context),
            borderRadius: BorderRadius.circular(AppRadii.control),
            border: Border.all(color: AppColors.hairline(context)),
          ),
          child: Icon(icon, color: AppColors.accent(context), size: 18),
        ),
        const Gap(8),
        Text(
          AppFormatters.toTitleCase(amenity),
          style: TextStyle(
            fontSize: 12,
            color: AppColors.inkSecondary(context),
          ),
        ),
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String title;
  final double amount;
  final bool isPeak;

  const _PriceRow({
    required this.title,
    required this.amount,
    this.isPeak = false,
  });

  @override
  Widget build(BuildContext context) {
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(
              isPeak ? Icons.bolt_rounded : Icons.schedule_rounded,
              size: 18,
              color: isPeak ? AppColors.warning : inkSecondary,
            ),
            const Gap(8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: inkPrimary,
              ),
            ),
          ],
        ),
        Text(
          '${AppFormatters.formatCurrency(amount)} / hr',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFeatures: kTabularNums,
            color: inkPrimary,
          ),
        ),
      ],
    );
  }
}

class _ExpandableDescription extends StatefulWidget {
  final String text;
  const _ExpandableDescription({required this.text});

  @override
  State<_ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<_ExpandableDescription> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _isExpanded ? null : 3,
          overflow: _isExpanded ? null : TextOverflow.fade,
          style: TextStyle(
            color: AppColors.inkSecondary(context),
            fontSize: 14,
            height: 1.5,
          ),
        ),
        const Gap(8),
        GestureDetector(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Text(
            _isExpanded ? 'Show less' : 'Read more',
            style: TextStyle(
              color: AppColors.accent(context),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
