import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../core/api_config.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/media_location_helper.dart';
import '../../core/responsive_layout.dart';
import '../../core/road_damage_form_fields.dart';
import '../../core/roxas_map_config.dart';
import '../../models/incident_model.dart';
import '../../services/api_client.dart';
import '../../services/incident_service.dart';

class MyReportTab extends StatefulWidget {
  final List<IncidentModel> myIncidents;
  final bool openCreateForm;
  final VoidCallback onConsumeCreateFlag;
  final Future<void> Function() onRefresh;
  final ValueChanged<IncidentModel> onIncidentCreated;

  const MyReportTab({
    super.key,
    required this.myIncidents,
    required this.openCreateForm,
    required this.onConsumeCreateFlag,
    required this.onRefresh,
    required this.onIncidentCreated,
  });

  @override
  State<MyReportTab> createState() => _MyReportTabState();
}

class _MyReportTabState extends State<MyReportTab> {
  final _formKey = GlobalKey<FormState>();
  final _lengthCtrl = TextEditingController();
  final _widthCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _miniMapCtrl = MapController();

  bool _showCreate = false;
  bool _submitting = false;
  bool _uploadingPhoto = false;
  bool _hybridMiniMap = true;
  bool _capturingGps = false;
  bool _showAllDistresses = false;

  String _selectedRoadType = RoadDamageCatalog.concreteRoad;
  late String _selectedDamageType;
  late String _selectedDistressType;

  XFile? _pickedImage;
  Uint8List? _pickedPhotoBytes;
  String? _uploadedPhotoUrl;
  LatLng _pinnedCoords = RoxasMapConfig.poblacionCenter;
  double? _gpsAccuracyMeters;
  DateTime _capturedAt = DateTime.now();
  List<RoxasRoadSegment> _roadNetwork = const [];

  @override
  void initState() {
    super.initState();
    _selectedDamageType =
        RoadDamageCatalog.defectsForRoadType(_selectedRoadType).first;
    _selectedDistressType = RoadDamageCatalog.recommendedDistressesFor(
      _selectedDamageType,
      roadType: _selectedRoadType,
    ).first;

    _lengthCtrl.addListener(_onDimensionChanged);
    _widthCtrl.addListener(_onDimensionChanged);

    _loadRoadNetwork();
    _showCreate = widget.openCreateForm;
    if (_showCreate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onConsumeCreateFlag();
        _captureGps(silent: true);
      });
    }
  }

  void _onDimensionChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadRoadNetwork() async {
    final roads = await RoxasMapConfig.loadRoadNetwork();
    if (!mounted) return;
    setState(() => _roadNetwork = roads);
  }

  @override
  void didUpdateWidget(covariant MyReportTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openCreateForm && !_showCreate) {
      setState(() {
        _showCreate = true;
        _capturedAt = DateTime.now();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onConsumeCreateFlag();
        _captureGps(silent: true);
      });
    }
  }

  @override
  void dispose() {
    _lengthCtrl.dispose();
    _widthCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _selectRoadType(String roadType) {
    final defects = RoadDamageCatalog.defectsForRoadType(roadType);
    final nextDamage =
        defects.contains(_selectedDamageType) ? _selectedDamageType : defects.first;
    final recommended = RoadDamageCatalog.recommendedDistressesFor(
      nextDamage,
      roadType: roadType,
    );
    final available = _showAllDistresses
        ? RoadDamageCatalog.allDistressesForRoadType(roadType)
        : recommended;
    final nextDistress = available.contains(_selectedDistressType)
        ? _selectedDistressType
        : recommended.first;

    setState(() {
      _selectedRoadType = roadType;
      _selectedDamageType = nextDamage;
      _selectedDistressType = nextDistress;
    });
  }

  void _selectDamageType(String damage) {
    final recommended = RoadDamageCatalog.recommendedDistressesFor(
      damage,
      roadType: _selectedRoadType,
    );
    setState(() {
      _selectedDamageType = damage;
      _selectedDistressType = recommended.first;
    });
  }

  Future<void> _captureGps({bool silent = false}) async {
    setState(() => _capturingGps = true);
    try {
      final res = await MediaLocationHelper.captureAccurateLocation();
      if (!mounted) return;
      if (res.coordinates != null) {
        setState(() {
          _pinnedCoords = res.coordinates!;
          _gpsAccuracyMeters = res.accuracyMeters;
          _capturedAt = DateTime.now();
        });
        _miniMapCtrl.move(res.coordinates!, 16.0);
        if (!silent) {
          MediaLocationHelper.showGpsStatusFeedback(context, res);
        }
      } else if (!silent) {
        MediaLocationHelper.showGpsStatusFeedback(context, res);
      }
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final result = await MediaLocationHelper.pickPhoto(
        context: context,
        source: source,
        preferredCamera: CameraDevice.rear,
      );
      if (result == null || !mounted) return;

      setState(() {
        _uploadingPhoto = true;
        _pickedImage = result.file;
        _pickedPhotoBytes = result.bytes;
        _capturedAt = DateTime.now();
      });

      final url = await ApiClient.instance.uploadImage(result.file);
      if (!mounted) return;
      setState(() {
        _uploadedPhotoUrl = url;
      });
      await _captureGps(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _submitReport() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final quantitySummary =
        formatQuantitySummary(_lengthCtrl.text, _widthCtrl.text);
    final measureVal = computeNumericMeasure(_lengthCtrl.text, _widthCtrl.text);
    if (quantitySummary.isEmpty || measureVal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter the distress measurement (Length and/or Width in meters).',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final extraNotes = _notesCtrl.text.trim();
      final description = [
        '$_selectedRoadType · $_selectedDamageType',
        'Distress: $_selectedDistressType',
        'Quantity: $quantitySummary',
        if (extraNotes.isNotEmpty) 'Notes: $extraNotes',
      ].join(' | ');

      final incident = await IncidentService.instance.createIncident(
        category: 'Damaged Road / Pothole',
        description: description,
        latitude: _pinnedCoords.latitude,
        longitude: _pinnedCoords.longitude,
        photoUrl: _uploadedPhotoUrl,
        roadType: _selectedRoadType,
        damageType: _selectedDamageType,
        distressType: _selectedDistressType,
        quantityMeasure: quantitySummary,
        measureValue: measureVal,
        capturedAt: _capturedAt,
      );
      if (!mounted) return;

      widget.onIncidentCreated(incident);
      _lengthCtrl.clear();
      _widthCtrl.clear();
      _notesCtrl.clear();
      setState(() {
        _pickedImage = null;
        _pickedPhotoBytes = null;
        _uploadedPhotoUrl = null;
        _showCreate = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Road damage report submitted! Track verification here.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit report: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showReportDetail(IncidentModel item) {
    final mediaUrl = ApiConfig.resolveMediaUrl(item.photoUrl);
    final stepIndex = switch (item.status) {
      'pending' => 1,
      'verified' => 2,
      'resolved' => 3,
      'rejected' => 0,
      _ => 1,
    };

    ResponsiveLayout.showAdaptiveSheet(
      context: context,
      maxDialogWidth: 600,
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.subtleBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.roadType != null
                            ? '${item.roadType} · ${item.damageType ?? item.category}'
                            : item.category,
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    StatusBadge(status: item.status),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Repair Progress',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mutedSlate,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: item.status == 'rejected' ? 0.15 : stepIndex / 3,
                    minHeight: 7,
                    backgroundColor: AppColors.inputFill,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      item.status == 'resolved'
                          ? AppColors.statusResolved
                          : item.status == 'rejected'
                              ? AppColors.statusRejected
                              : AppColors.primaryOrange,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Submitted', style: _progressLabelStyle(stepIndex >= 1)),
                    Text('Verified', style: _progressLabelStyle(stepIndex >= 2)),
                    Text('Resolved', style: _progressLabelStyle(stepIndex >= 3)),
                  ],
                ),
                const SizedBox(height: 16),
                if (mediaUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      mediaUrl,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (item.roadType != null ||
                    item.distressType != null ||
                    item.quantityMeasure != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryOrange.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.roadType != null)
                          Text(
                            'Surface: ${item.roadType}${item.damageType != null ? " · ${item.damageType}" : ""}',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryOrange,
                            ),
                          ),
                        if (item.distressType != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              'Distress: ${item.distressType}',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                        if (item.quantityMeasure != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              'Quantity: ${item.quantityMeasure}',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  item.description,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Pinned Coordinates: ${item.latitude.toStringAsFixed(5)}, ${item.longitude.toStringAsFixed(5)}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.mutedSlate,
                  ),
                ),
                if (item.adminNote != null &&
                    item.adminNote!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.softOffWhite,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Official Update: ${item.adminNote}',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  TextStyle _progressLabelStyle(bool active) => GoogleFonts.inter(
        fontSize: 11.5,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? AppColors.primaryOrange : AppColors.mutedSlate,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.softOffWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        title: Text(
          'My Report',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SegmentBtn(
                      label: 'Submitted (${widget.myIncidents.length})',
                      selected: !_showCreate,
                      onTap: () => setState(() => _showCreate = false),
                    ),
                  ),
                  Expanded(
                    child: _SegmentBtn(
                      label: '+ New Report',
                      selected: _showCreate,
                      onTap: () => setState(() {
                        _showCreate = true;
                        _capturedAt = DateTime.now();
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _showCreate ? _buildCreateForm() : _buildReportList(),
    );
  }

  Widget _buildReportList() {
    return RefreshIndicator(
      color: AppColors.primaryOrange,
      onRefresh: widget.onRefresh,
      child: widget.myIncidents.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 60),
                SoftCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.assignment_add,
                        color: AppColors.primaryOrange,
                        size: 42,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No road damage reports yet',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Submit a road damage report to notify local engineering teams and track repair progress.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.mutedSlate,
                        ),
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: 'Create First Report',
                        onPressed: () => setState(() => _showCreate = true),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: ResponsiveLayout.pagePadding(context),
              child: ResponsiveLayout.constrain(
                maxWidth: 1120,
                child: ResponsiveCardGrid(
                  tabletColumns: 2,
                  laptopColumns: 2,
                  spacing: 12,
                  children: widget.myIncidents.map((item) {
                    final photo = ApiConfig.resolveMediaUrl(item.photoUrl);
                    final dateText = item.createdAt != null
                        ? DateFormat('MMM d, h:mm a')
                            .format(item.createdAt!.toLocal())
                        : 'Just now';

                    return SoftCard(
                      onTap: () => _showReportDetail(item),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: photo != null
                                ? Image.network(
                                    photo,
                                    width: 68,
                                    height: 68,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => _thumbFallback(),
                                  )
                                : _thumbFallback(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.roadType != null
                                            ? '${item.roadType} · ${item.damageType ?? item.category}'
                                            : item.category,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.charcoal,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusBadge(status: item.status),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  item.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: AppColors.mutedSlate,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  dateText,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: AppColors.placeholderGray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
    );
  }

  Widget _thumbFallback() {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: AppColors.primaryOrange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.add_road_rounded,
        color: AppColors.primaryOrange,
        size: 28,
      ),
    );
  }

  Widget _buildCreateForm() {
    final quantitySummary =
        formatQuantitySummary(_lengthCtrl.text, _widthCtrl.text);
    final timestampFormatted =
        DateFormat('MMM d, yyyy · hh:mm:ss a').format(_capturedAt.toLocal());

    return SingleChildScrollView(
      padding: ResponsiveLayout.pagePadding(context),
      child: ResponsiveLayout.constrain(
        maxWidth: 780,
        child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Photo Capture / Upload + Locked Timestamp/GPS Header (synced with Map flow)
            Text(
              'Photo Evidence',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(height: 8),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: _uploadingPhoto ? 'Uploading...' : 'Camera',
                          icon: Icons.camera_alt_outlined,
                          onPressed: _uploadingPhoto
                              ? null
                              : () => _pickPhoto(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SecondaryButton(
                          label: 'Gallery',
                          icon: Icons.photo_library_outlined,
                          onPressed: _uploadingPhoto
                              ? null
                              : () => _pickPhoto(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  if (_pickedPhotoBytes != null) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        children: [
                          Image.memory(
                            _pickedPhotoBytes!,
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              onPressed: _uploadingPhoto
                                  ? null
                                  : () => setState(() {
                                        _pickedImage = null;
                                        _pickedPhotoBytes = null;
                                        _uploadedPhotoUrl = null;
                                      }),
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    Colors.black.withValues(alpha: 0.68),
                                foregroundColor: AppColors.pureWhite,
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              tooltip: 'Remove photo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_uploadedPhotoUrl != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.statusResolved,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Uploaded: ${_pickedImage?.name ?? _uploadedPhotoUrl}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.statusResolved,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.softOffWhite,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Exact GPS: ${_pinnedCoords.latitude.toStringAsFixed(6)}, ${_pinnedCoords.longitude.toStringAsFixed(6)}${_gpsAccuracyMeters != null ? ' (±${_gpsAccuracyMeters!.round()} m)' : ''}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Timestamp: $timestampFormatted',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppColors.mutedSlate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Synchronized Road Damage Choices (same as Map -> Report Road Damage)
            RoadDamageClassificationSection(
              selectedRoadType: _selectedRoadType,
              selectedDamageType: _selectedDamageType,
              selectedDistressType: _selectedDistressType,
              showAllDistresses: _showAllDistresses,
              lengthCtrl: _lengthCtrl,
              widthCtrl: _widthCtrl,
              notesCtrl: _notesCtrl,
              computedQuantitySummary: quantitySummary,
              onRoadTypeChanged: _selectRoadType,
              onDamageTypeChanged: _selectDamageType,
              onDistressTypeChanged: (d) =>
                  setState(() => _selectedDistressType = d),
              onToggleShowAllDistresses: () =>
                  setState(() => _showAllDistresses = !_showAllDistresses),
            ),
            const SizedBox(height: 18),

            // Pin Location on Roxas, Oriental Mindoro Map
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '5. Pin Location (Roxas, Oriental Mindoro)',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                TextButton.icon(
                  onPressed: _capturingGps ? null : _captureGps,
                  icon: const Icon(
                    Icons.my_location_rounded,
                    size: 16,
                    color: AppColors.primaryOrange,
                  ),
                  label: Text(
                    _capturingGps ? 'Locating...' : 'Use GPS',
                    style: GoogleFonts.inter(
                      color: AppColors.primaryOrange,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            SoftCard(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  SizedBox(
                    height: 200,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        children: [
                          FlutterMap(
                            mapController: _miniMapCtrl,
                            options: MapOptions(
                              initialCenter: _pinnedCoords,
                              initialZoom: 14.0,
                              minZoom: RoxasMapConfig.minZoom,
                              maxZoom: RoxasMapConfig.maxZoom,
                              cameraConstraint: CameraConstraint.containCenter(
                                bounds: RoxasMapConfig.bounds,
                              ),
                              onTap: (_, latLng) {
                                setState(
                                  () => _pinnedCoords =
                                      RoxasMapConfig.clampToRoxas(latLng),
                                );
                              },
                            ),
                            children: [
                              if (_hybridMiniMap) ...[
                                TileLayer(
                                  urlTemplate:
                                      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                                  userAgentPackageName: 'com.infraksyon.app',
                                ),
                                TileLayer(
                                  urlTemplate:
                                      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
                                  userAgentPackageName: 'com.infraksyon.app',
                                ),
                                TileLayer(
                                  urlTemplate:
                                      'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
                                  userAgentPackageName: 'com.infraksyon.app',
                                ),
                              ] else
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.infraksyon.app',
                                ),
                              PolylineLayer(
                                polylines: RoxasMapConfig.buildRoadPolylines(
                                  _roadNetwork,
                                  isHybrid: _hybridMiniMap,
                                ),
                              ),
                              PolygonLayer(
                                polygons: [
                                  RoxasMapConfig.buildMunicipalityOnlyMask(
                                    isHybrid: _hybridMiniMap,
                                  ),
                                ],
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: _pinnedCoords,
                                    width: 40,
                                    height: 40,
                                    child: const Icon(
                                      Icons.location_on_rounded,
                                      color: AppColors.primaryOrange,
                                      size: 38,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: ActionChip(
                              backgroundColor: AppColors.pureWhite,
                              label: Text(
                                _hybridMiniMap ? 'Hybrid' : 'Street',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: () {
                                setState(() => _hybridMiniMap = !_hybridMiniMap);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap map to move pin · ${_pinnedCoords.latitude.toStringAsFixed(5)}, ${_pinnedCoords.longitude.toStringAsFixed(5)}',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: AppColors.mutedSlate,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            PrimaryButton(
              label: 'Submit Road Damage Report',
              loading: _submitting,
              icon: Icons.send_rounded,
              onPressed: _submitReport,
            ),
            const SizedBox(height: 24),
          ],
        ),
        ),
      ),
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.pureWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.primaryOrange : AppColors.mutedSlate,
          ),
        ),
      ),
    );
  }
}
