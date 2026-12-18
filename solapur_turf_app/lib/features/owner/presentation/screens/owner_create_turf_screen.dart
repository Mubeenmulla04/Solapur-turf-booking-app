import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../turf/domain/entities/turf_listing.dart';
import 'owner_dashboard_screen.dart';
import 'owner_manage_turfs_screen.dart';

class OwnerCreateTurfScreen extends ConsumerStatefulWidget {
  final TurfListing? editTurf;
  const OwnerCreateTurfScreen({super.key, this.editTurf});

  @override
  ConsumerState<OwnerCreateTurfScreen> createState() =>
      _OwnerCreateTurfScreenState();
}

class _OwnerCreateTurfScreenState extends ConsumerState<OwnerCreateTurfScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pinCodeCtrl = TextEditingController();
  final _pitchSizeCtrl = TextEditingController(text: '5v5');
  final _hourlyRateCtrl = TextEditingController();
  final _peakHourlyRateCtrl = TextEditingController();

  String _sport = 'FOOTBALL';
  String _surface = 'ARTIFICIAL_GRASS';
  bool _isIndoor = false;
  bool _isLoading = false;
  final List<String> _existingImageUrls = [];
  final List<File> _uploadedImages = [];
  TimeOfDay _openTime = const TimeOfDay(hour: 6, minute: 0);
  TimeOfDay _closeTime = const TimeOfDay(hour: 23, minute: 0);

  @override
  void initState() {
    super.initState();
    if (widget.editTurf != null) {
      _initEditData(widget.editTurf!);
    } else {
      _loadOwnerData();
    }
  }

  void _initEditData(TurfListing turf) {
    _nameCtrl.text = turf.turfName;
    _descCtrl.text = turf.description ?? '';
    _addressCtrl.text = turf.address;
    _cityCtrl.text = turf.city;
    _stateCtrl.text = turf.state;
    _pinCodeCtrl.text = turf.pincode;
    _pitchSizeCtrl.text = turf.size ?? '';
    _hourlyRateCtrl.text = turf.hourlyRate.toString();
    _peakHourlyRateCtrl.text = turf.peakHourRate?.toString() ?? '';

    String mapSport(SportType s) {
      return s.name
          .toUpperCase()
          .replaceAll('CRICKET', 'BOX_CRICKET')
          .replaceAll('BOX_BOX_CRICKET', 'BOX_CRICKET');
    }

    String mapSurface(SurfaceType s) {
      if (s == SurfaceType.artificialGrass) return 'ARTIFICIAL_GRASS';
      if (s == SurfaceType.naturalGrass) return 'NATURAL_GRASS';
      if (s == SurfaceType.syntheticHardCourt) return 'SYNTHETIC_HARD_COURT';
      return s.name.toUpperCase();
    }

    final mappedSport = mapSport(turf.sportType);
    final mappedSurface = mapSurface(turf.surfaceType);

    const validSports = [
      'FOOTBALL',
      'BOX_CRICKET',
      'BASKETBALL',
      'VOLLEYBALL',
      'TENNIS',
      'BADMINTON',
      'MULTI_SPORT',
    ];
    const validSurfaces = [
      'ARTIFICIAL_GRASS',
      'NATURAL_GRASS',
      'CONCRETE',
      'WOODEN',
      'SYNTHETIC_HARD_COURT',
      'CLAY',
    ];

    _sport = validSports.contains(mappedSport) ? mappedSport : 'FOOTBALL';
    _surface =
        validSurfaces.contains(mappedSurface) ? mappedSurface : 'ARTIFICIAL_GRASS';
    _isIndoor = turf.size?.toLowerCase().contains('indoor') ?? false;
    _existingImageUrls
      ..clear()
      ..addAll(turf.imageUrls ?? const []);
  }

  Future<void> _loadOwnerData() async {
    try {
      final res = await ref.read(apiClientProvider).get('/owners/me');
      if (res.data != null && res.data['data'] is Map) {
        final data = res.data['data'] as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _nameCtrl.text = data['businessName'] ?? '';
            _addressCtrl.text = data['addressLine1'] ?? '';
            _cityCtrl.text = data['city'] ?? 'Solapur';
            _stateCtrl.text = data['state'] ?? 'Maharashtra';
            _pinCodeCtrl.text = data['pinCode'] ?? '';
          });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pinCodeCtrl.dispose();
    _pitchSizeCtrl.dispose();
    _hourlyRateCtrl.dispose();
    _peakHourlyRateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _openTime : _closeTime,
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _openTime = picked;
        } else {
          _closeTime = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final openMins = _openTime.hour * 60 + _openTime.minute;
    final closeMins = _closeTime.hour * 60 + _closeTime.minute;
    if (openMins >= closeMins) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Opening time must be before closing time'),
          backgroundColor: AppColors.negative(context),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);

    try {
      final dio = ref.read(apiClientProvider);

      String formatTime(TimeOfDay td) =>
          '${td.hour.toString().padLeft(2, '0')}:${td.minute.toString().padLeft(2, '0')}:00';

      final isEdit = widget.editTurf != null;
      final endpoint = isEdit ? '/turfs/${widget.editTurf!.turfId}' : '/turfs';
      final payload = {
        'turfName': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'state': _stateCtrl.text.trim(),
        'pinCode': _pinCodeCtrl.text.trim(),
        'sportType': _sport,
        'surfaceType': _surface,
        'pitchSize': _pitchSizeCtrl.text.trim(),
        'isIndoor': _isIndoor,
        'hourlyRate': double.parse(_hourlyRateCtrl.text.trim()),
        'peakHourRate': _peakHourlyRateCtrl.text.trim().isNotEmpty
            ? double.parse(_peakHourlyRateCtrl.text.trim())
            : null,
        'openingTime': formatTime(_openTime),
        'closingTime': formatTime(_closeTime),
      };

      final createRes = isEdit
          ? await dio.put(endpoint, data: payload)
          : await dio.post(endpoint, data: payload);

      final turfId =
          isEdit ? widget.editTurf!.turfId : createRes.data['data']['turfId'];

      if (_uploadedImages.isNotEmpty && turfId != null) {
        final formData = FormData();
        for (final file in _uploadedImages) {
          final fileName = file.uri.pathSegments.isNotEmpty
              ? file.uri.pathSegments.last
              : 'turf_image.jpg';
          formData.files.add(MapEntry(
            'images',
            await MultipartFile.fromFile(file.path, filename: fileName),
          ));
        }
        await dio.post('/turfs/$turfId/images', data: formData);
      }

      ref.invalidate(myTurfsProvider);
      ref.invalidate(ownerStatsProvider);

      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                widget.editTurf != null ? 'Turf updated' : 'Turf registered'),
            backgroundColor: AppColors.positive(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (widget.editTurf != null) {
          Navigator.pop(context);
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go('/owner/dashboard');
        }
      }
    } catch (e, st) {
      if (mounted) {
        HapticFeedback.vibrate();
        debugPrint('Error creating turf: $e\n$st');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Failed: ${e.toString().replaceAll("Exception:", "")}'),
            backgroundColor: AppColors.negative(context),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const sports = [
      'FOOTBALL',
      'BOX_CRICKET',
      'BASKETBALL',
      'VOLLEYBALL',
      'TENNIS',
      'BADMINTON',
      'MULTI_SPORT',
    ];
    const surfaces = [
      'ARTIFICIAL_GRASS',
      'NATURAL_GRASS',
      'CONCRETE',
      'WOODEN',
      'SYNTHETIC_HARD_COURT',
      'CLAY',
    ];
    final accent = AppColors.accent(context);
    final hairline = AppColors.hairline(context);
    final inkPrimary = AppColors.inkPrimary(context);
    final inkSecondary = AppColors.inkSecondary(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlayStyle(context),
      child: Scaffold(
        backgroundColor: AppColors.canvas(context),
        appBar: AppBar(
          title: Text(widget.editTurf != null ? 'Edit turf' : 'Register turf'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.editTurf != null
                              ? 'Update venue details'
                              : 'Register venue',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: inkPrimary,
                          ),
                        ),
                        const Gap(4),
                        Text(
                          widget.editTurf != null
                              ? 'Modify property specifications and pricing.'
                              : 'Provide turf address, specifications, operating hours, and pricing.',
                          style: TextStyle(fontSize: 13, color: inkSecondary),
                        ),
                      ],
                    ),
                  ),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Property identity', Icons.title_rounded),
                  const Gap(12),
                  _buildCardGroup(context, [
                    AppTextField(
                      label: 'Turf name',
                      hint: 'e.g. Apex Sports Arena',
                      controller: _nameCtrl,
                      validator: (v) =>
                          AppValidators.required(v, fieldName: 'Name'),
                      prefixIcon: const Icon(Icons.stadium_outlined, size: 18),
                      enabled: !_isLoading,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const Gap(16),
                    AppTextField(
                      label: 'Description and amenities',
                      hint: 'Pitch size, floodlights, seating, and parking',
                      controller: _descCtrl,
                      maxLines: 3,
                      enabled: !_isLoading,
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Location details', Icons.location_on_outlined),
                  const Gap(12),
                  _buildCardGroup(context, [
                    AppTextField(
                      label: 'Complete address',
                      hint: 'Street and landmark',
                      controller: _addressCtrl,
                      validator: (v) =>
                          AppValidators.required(v, fieldName: 'Address'),
                      prefixIcon: const Icon(Icons.map_outlined, size: 18),
                      enabled: !_isLoading,
                    ),
                    const Gap(16),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'City',
                            controller: _cityCtrl,
                            validator: (v) =>
                                AppValidators.required(v, fieldName: 'City'),
                            enabled: !_isLoading,
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: AppTextField(
                            label: 'State',
                            controller: _stateCtrl,
                            validator: (v) =>
                                AppValidators.required(v, fieldName: 'State'),
                            enabled: !_isLoading,
                          ),
                        ),
                      ],
                    ),
                    const Gap(16),
                    AppTextField(
                      label: 'Pincode',
                      controller: _pinCodeCtrl,
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          AppValidators.required(v, fieldName: 'Pincode'),
                      enabled: !_isLoading,
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Facility specifications', Icons.tune_rounded),
                  const Gap(12),
                  _buildCardGroup(context, [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _sport,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Primary sport',
                              isDense: true,
                            ),
                            items: sports
                                .map((s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        s.replaceAll('_', ' '),
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ))
                                .toList(),
                            onChanged: _isLoading
                                ? null
                                : (v) => setState(() => _sport = v!),
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _surface,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Surface type',
                              isDense: true,
                            ),
                            items: surfaces
                                .map((s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        s.replaceAll('_', ' '),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ))
                                .toList(),
                            onChanged: _isLoading
                                ? null
                                : (v) => setState(() => _surface = v!),
                          ),
                        ),
                      ],
                    ),
                    const Gap(16),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Pitch size',
                            hint: 'e.g. 5v5',
                            controller: _pitchSizeCtrl,
                            validator: (v) =>
                                AppValidators.required(v, fieldName: 'Size'),
                            enabled: !_isLoading,
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              'Indoor turf',
                              style: TextStyle(fontSize: 13, color: inkPrimary),
                            ),
                            trailing: Switch(
                              value: _isIndoor,
                              activeThumbColor: accent,
                              onChanged: _isLoading
                                  ? null
                                  : (v) => setState(() => _isIndoor = v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Operating hours', Icons.schedule_rounded),
                  const Gap(12),
                  _buildCardGroup(context, [
                    Row(
                      children: [
                        Expanded(
                          child: _TimeTile(
                            label: 'Opening time',
                            time: _openTime.format(context),
                            onTap: () => _pickTime(true),
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: _TimeTile(
                            label: 'Closing time',
                            time: _closeTime.format(context),
                            onTap: () => _pickTime(false),
                          ),
                        ),
                      ],
                    ),
                  ]),
                  const Gap(24),

                  _buildSectionHeader(context, 'Media and photos',
                      Icons.collections_outlined),
                  const Gap(12),
                  _buildCardGroup(context, [
                    Container(
                      height: 112,
                      decoration: BoxDecoration(
                        color: AppColors.raised(context),
                        border: Border.all(color: hairline),
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          if (_uploadedImages.length >= 5) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Maximum 5 images allowed.')),
                            );
                            return;
                          }
                          final picker = ImagePicker();
                          final xfiles = await picker.pickMultiImage(
                              limit: 5 - _uploadedImages.length);
                          if (xfiles.isNotEmpty) {
                            setState(() {
                              _uploadedImages
                                  .addAll(xfiles.map((e) => File(e.path)));
                            });
                          }
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                color: accent, size: 24),
                            const Gap(8),
                            Text(
                              'Tap to upload turf photos',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: inkPrimary,
                              ),
                            ),
                            const Gap(4),
                            Text(
                              'JPG or PNG (up to 5 MB each)',
                              style:
                                  TextStyle(fontSize: 12, color: inkSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_existingImageUrls.isNotEmpty) ...[
                      const Gap(12),
                      Text(
                        'Saved photos (${_existingImageUrls.length})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          fontFeatures: kTabularNums,
                          color: inkSecondary,
                        ),
                      ),
                      const Gap(8),
                      SizedBox(
                        height: 80,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _existingImageUrls.length,
                          separatorBuilder: (_, __) => const Gap(12),
                          itemBuilder: (context, index) {
                            return Container(
                              width: 100,
                              decoration: BoxDecoration(
                                color: AppColors.raised(context),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.control),
                                border: Border.all(color: hairline),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.network(
                                _existingImageUrls[index],
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Icon(Icons.broken_image_outlined,
                                      color: AppColors.inkMuted(context)),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    if (_uploadedImages.isNotEmpty) ...[
                      const Gap(12),
                      SizedBox(
                        height: 80,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _uploadedImages.length,
                          separatorBuilder: (_, __) => const Gap(12),
                          itemBuilder: (context, index) {
                            return Container(
                              width: 100,
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft(context),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.control),
                                border: Border.all(color: accent),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(_uploadedImages[index],
                                      fit: BoxFit.cover),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() =>
                                            _uploadedImages.removeAt(index));
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.55),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.close_rounded,
                                            color: Colors.white, size: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ]),
                  const Gap(24),

                  _buildSectionHeader(
                      context, 'Pricing', Icons.currency_rupee_rounded),
                  const Gap(12),
                  _buildCardGroup(context, [
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Hourly rate (₹)',
                            hint: 'e.g. 1000',
                            controller: _hourlyRateCtrl,
                            validator: AppValidators.positiveNumber,
                            keyboardType: TextInputType.number,
                            prefixIcon:
                                const Icon(Icons.payments_outlined, size: 18),
                            enabled: !_isLoading,
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: AppTextField(
                            label: 'Peak rate (₹)',
                            hint: 'Optional',
                            controller: _peakHourlyRateCtrl,
                            keyboardType: TextInputType.number,
                            prefixIcon:
                                const Icon(Icons.trending_up_rounded, size: 18),
                            enabled: !_isLoading,
                          ),
                        ),
                      ],
                    ),
                  ]),
                  const Gap(32),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : Text(widget.editTurf != null
                              ? 'Save Turf Changes'
                              : 'Publish Turf'),
                    ),
                  ),
                  if (widget.editTurf != null) ...[
                    const Gap(12),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel Edit'),
                    ),
                  ],
                  const Gap(32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
      BuildContext context, String title, IconData icon) {
    final sec = AppColors.inkSecondary(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: sec),
        const Gap(8),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: sec,
          ),
        ),
      ],
    );
  }

  Widget _buildCardGroup(BuildContext context, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  final String label;
  final String time;
  final VoidCallback onTap;

  const _TimeTile({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.raised(context),
          border: Border.all(color: AppColors.hairline(context)),
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary(context),
                  ),
                ),
                Icon(Icons.access_time_rounded,
                    size: 14, color: AppColors.accent(context)),
              ],
            ),
            const Gap(8),
            Text(
              time,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontFeatures: kTabularNums,
                color: AppColors.inkPrimary(context),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
