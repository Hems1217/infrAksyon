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

enum MapViewMode { hybrid, street }

class MapTab extends StatefulWidget {
  final List<IncidentModel> liveIncidents;
  final VoidCallback onReportIssueTap;
  final ValueChanged<IncidentModel>? onIncidentCreated;
  final bool openReportFlow;
  final VoidCallback? onConsumeReportFlow;

  const MapTab({
    super.key,
    required this.liveIncidents,
    required this.onReportIssueTap,
    this.onIncidentCreated,
    this.openReportFlow = false,
    this.onConsumeReportFlow,
  });

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  final MapController _mapController = MapController();
  MapViewMode _mode = MapViewMode.hybrid;

  // Locked center: Municipality of Roxas, Oriental Mindoro
  static const LatLng _defaultCenter = RoxasMapConfig.municipalCenter;
  LatLng? _userLocation;
  double? _userAccuracyMeters;
  double _zoom = RoxasMapConfig.defaultZoom;
  double _rotation = 0.0;
  bool _is3dView = false;
  bool _locating = false;
  bool _pinLocationMode = false;
  bool _startingCameraReport = false;
  List<RoxasRoadSegment> _roadNetwork = const [];

  @override
  void initState() {
    super.initState();
    _loadRoadNetwork();
    _locateUser(moveCamera: false);
    if (widget.openReportFlow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onConsumeReportFlow?.call();
        _startRoadDamageReportFlow();
      });
    }
  }

  @override
  void didUpdateWidget(covariant MapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openReportFlow && !oldWidget.openReportFlow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onConsumeReportFlow?.call();
        _startRoadDamageReportFlow();
      });
    }
  }

  Future<void> _loadRoadNetwork() async {
    final roads = await RoxasMapConfig.loadRoadNetwork();
    if (!mounted) return;
    setState(() => _roadNetwork = roads);
  }

  Future<GpsLockResult> _locateUser({
    bool moveCamera = true,
    bool showFeedback = false,
  }) async {
    setState(() => _locating = true);
    try {
      final result = await MediaLocationHelper.captureAccurateLocation();
      if (!mounted) return result;
      if (result.isLocked && result.coordinates != null) {
        setState(() {
          _userLocation = result.coordinates;
          _userAccuracyMeters = result.accuracyMeters;
        });
        if (moveCamera) {
          _mapController.move(result.coordinates!, 16.5);
        }
      } else if (showFeedback) {
        MediaLocationHelper.showGpsStatusFeedback(context, result);
      }
      return result;
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<CapturedPhotoResult?> _capturePhotoWithSource(ImageSource source) async {
    try {
      return await MediaLocationHelper.pickPhoto(
        context: context,
        source: source,
        preferredCamera: CameraDevice.rear,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not access camera/photo: $e')),
        );
      }
      return null;
    }
  }

  Future<void> _startRoadDamageReportFlow() async {
    if (_startingCameraReport) return;
    setState(() => _startingCameraReport = true);

    try {
      // 1. Open camera immediately (or safe file picker fallback on desktop)
      final photoResult = await _capturePhotoWithSource(ImageSource.camera);
      if (photoResult == null || !mounted) return;

      // 2. Capture high-accuracy GPS coordinates & timestamp at capture moment
      final capturedAt = DateTime.now();
      final gpsResult = await _locateUser(moveCamera: true, showFeedback: false);
      if (!mounted) return;

      final candidateGps = gpsResult.coordinates ??
          _userLocation ??
          _mapController.camera.center;
      final exactGps = RoxasMapConfig.clampToRoxas(candidateGps);
      final accuracyMeters = gpsResult.isLocked
          ? gpsResult.accuracyMeters
          : _userAccuracyMeters;

      // 3. Open the Road Damage Confirmation & Classification Sheet
      final created = await ResponsiveLayout.showAdaptiveSheet<IncidentModel>(
        context: context,
        maxDialogWidth: 640,
        builder: (ctx) => _RoadDamageReportSheet(
          initialPhoto: photoResult.file,
          initialPhotoBytes: photoResult.bytes,
          initialLocation: exactGps,
          initialAccuracyMeters: accuracyMeters,
          initialTimestamp: capturedAt,
          onRetakePhoto: () async {
            final chosenSource = await MediaLocationHelper.choosePhotoSourceSheet(
              context,
              title: 'Retake Road Damage Photo',
            );
            if (chosenSource == null || !mounted) return null;
            final nextPhoto = await _capturePhotoWithSource(chosenSource);
            if (nextPhoto == null || !mounted) return null;
            final refreshedGps = await _locateUser(moveCamera: false);
            return (
              file: nextPhoto.file,
              bytes: nextPhoto.bytes,
              location: refreshedGps.coordinates ?? exactGps,
              accuracyMeters: refreshedGps.accuracyMeters ?? accuracyMeters,
              timestamp: DateTime.now(),
            );
          },
          onRelockGps: () async {
            final refreshed = await _locateUser(
              moveCamera: false,
              showFeedback: true,
            );
            return (
              location: refreshed.coordinates,
              accuracyMeters: refreshed.accuracyMeters,
            );
          },
        ),
      );

      if (created != null && mounted) {
        widget.onIncidentCreated?.call(created);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Road damage report submitted! Track verification in My Report.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _startingCameraReport = false);
    }
  }

  void _zoomBy(double delta) {
    final next = (_zoom + delta).clamp(RoxasMapConfig.minZoom, RoxasMapConfig.maxZoom);
    setState(() => _zoom = next);
    _mapController.move(_mapController.camera.center, next);
  }

  void _toggle3dView() {
    setState(() {
      _is3dView = !_is3dView;
      if (!_is3dView) {
        _rotation = 0.0;
        _mapController.rotate(0.0);
      } else if (_zoom < 14.0) {
        _zoom = 15.2;
        _mapController.move(_mapController.camera.center, 15.2);
      }
    });
  }

  void _rotateBy(double deltaDeg) {
    final next = (_rotation + deltaDeg) % 360;
    setState(() => _rotation = next);
    _mapController.rotate(next);
  }

  Future<void> _centerAndPinMyLocation() async {
    final gpsResult = await _locateUser(moveCamera: false, showFeedback: true);
    if (!mounted) return;
    final hasValidGps =
        gpsResult.isLocked && gpsResult.coordinates != null;
    final target = hasValidGps
        ? gpsResult.coordinates!
        : (_userLocation != null && RoxasMapConfig.isInsideRoxas(_userLocation!)
            ? _userLocation!
            : RoxasMapConfig.poblacionCenter);
    setState(() {
      _userLocation = target;
      if (gpsResult.accuracyMeters != null) {
        _userAccuracyMeters = gpsResult.accuracyMeters;
      }
      _zoom = 16.8;
      _rotation = 0.0;
    });
    _mapController.moveAndRotate(target, 16.8, 0.0);
    if (hasValidGps) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            'Centered on GPS (±${(gpsResult.accuracyMeters ?? 0).round()} m): ${target.latitude.toStringAsFixed(5)}, ${target.longitude.toStringAsFixed(5)}',
          ),
        ),
      );
    }
  }

  void _showIncidentSheet(IncidentModel incident) {
    final resolvedPhoto = ApiConfig.resolveMediaUrl(incident.photoUrl);
    final timeSource = incident.capturedAt ?? incident.createdAt;
    final dateText = timeSource != null
        ? DateFormat('MMM d, yyyy · h:mm a').format(timeSource.toLocal())
        : 'Reported recently';

    ResponsiveLayout.showAdaptiveSheet(
      context: context,
      maxDialogWidth: 560,
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            incident.roadType != null
                                ? '${incident.roadType} · ${incident.damageType ?? incident.category}'
                                : incident.category,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            '${incident.reporterBarangay} · $dateText',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(status: incident.status),
                  ],
                ),
                const SizedBox(height: 14),
                if (resolvedPhoto != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      resolvedPhoto,
                      height: 170,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (incident.distressType != null ||
                    incident.quantityMeasure != null) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (incident.distressType != null)
                        _DetailChip(
                          icon: Icons.warning_amber_rounded,
                          label: 'Distress: ${incident.distressType}',
                        ),
                      if (incident.quantityMeasure != null)
                        _DetailChip(
                          icon: Icons.straighten_rounded,
                          label: 'Quantity: ${incident.quantityMeasure}',
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  incident.description,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Exact GPS: ${incident.latitude.toStringAsFixed(5)}, ${incident.longitude.toStringAsFixed(5)}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.mutedSlate,
                  ),
                ),
                if (incident.adminNote != null &&
                    incident.adminNote!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.softOffWhite,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Engineering Note: ${incident.adminNote}',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.mutedSlate,
                        fontWeight: FontWeight.w500,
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

  @override
  Widget build(BuildContext context) {
    final roxasIncidents = widget.liveIncidents
        .where((i) => RoxasMapConfig.isInsideRoxas(LatLng(i.latitude, i.longitude)))
        .toList();

    final center = _userLocation != null &&
            RoxasMapConfig.isInsideRoxas(_userLocation!)
        ? _userLocation!
        : _defaultCenter;

    return Scaffold(
      backgroundColor:
          _mode == MapViewMode.hybrid ? const Color(0xFF0F172A) : const Color(0xFFEEF2F7),
      body: Stack(
        children: [
          ClipRect(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _is3dView ? 0.56 : 0.0),
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              builder: (context, tilt, child) {
                if (tilt <= 0.001) return child!;
                final scale = 1.0 + (tilt * 0.68);
                final matrix = Matrix4.identity()
                  ..setEntry(3, 2, 0.0013)
                  ..rotateX(-tilt)
                  ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));
                return Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: child,
                );
              },
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: _zoom,
                  initialRotation: _rotation,
                  minZoom: RoxasMapConfig.minZoom,
                  maxZoom: RoxasMapConfig.maxZoom,
                  cameraConstraint: CameraConstraint.containCenter(
                    bounds: RoxasMapConfig.bounds,
                  ),
                  onPositionChanged: (camera, _) {
                    _zoom = camera.zoom;
                    _rotation = camera.rotation;
                  },
                  onTap: (_, tappedPoint) {
                    if (_pinLocationMode) {
                      final clamped = RoxasMapConfig.clampToRoxas(tappedPoint);
                      setState(() {
                        _userLocation = clamped;
                        _pinLocationMode = false;
                      });
                      _mapController.move(clamped, _zoom.clamp(15.5, 18.0));
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 2),
                          content: Text(
                            'My location pinned at ${clamped.latitude.toStringAsFixed(5)}, ${clamped.longitude.toStringAsFixed(5)}',
                          ),
                        ),
                      );
                    }
                  },
                ),
                children: [
                  if (_mode == MapViewMode.hybrid) ...[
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
                  // Major Roads, Minor Roads & Streets strictly inside Roxas, Oriental Mindoro
                  PolylineLayer(
                    polylines: RoxasMapConfig.buildRoadPolylines(
                      _roadNetwork,
                      isHybrid: _mode == MapViewMode.hybrid,
                    ),
                  ),
                  // Inverse Municipal Mask: hides all other municipalities outside Roxas, Oriental Mindoro
                  PolygonLayer(
                    polygons: [
                      RoxasMapConfig.buildMunicipalityOnlyMask(
                        isHybrid: _mode == MapViewMode.hybrid,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      if (_userLocation != null)
                        Marker(
                          point: _userLocation!,
                          width: 136,
                          height: 82,
                          alignment: Alignment.topCenter,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A73E8),
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.24),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  '• My Location',
                                  style: GoogleFonts.inter(
                                    color: AppColors.pureWhite,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A73E8)
                                      .withValues(alpha: 0.22),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF1A73E8)
                                        .withValues(alpha: 0.45),
                                    width: 1.2,
                                  ),
                                ),
                                child: Center(
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1A73E8),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.pureWhite,
                                        width: 3,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.28),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ...roxasIncidents.map((incident) {
                        final isResolved = incident.status == 'resolved';
                        final pinColor = isResolved
                            ? AppColors.statusResolved
                            : AppColors.primaryOrange;

                        return Marker(
                          point: LatLng(incident.latitude, incident.longitude),
                          width: 190,
                          height: _is3dView ? 78 : 68,
                          alignment: Alignment.topCenter,
                          child: GestureDetector(
                            onTap: () => _showIncidentSheet(incident),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.charcoal
                                        .withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(999),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.22),
                                        blurRadius: _is3dView ? 10 : 6,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '• ${incident.shortCategory} · ${incident.reporterBarangay}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: AppColors.pureWhite,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: AppColors.pureWhite,
                                    shape: BoxShape.circle,
                                    border:
                                        Border.all(color: pinColor, width: 3),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.22),
                                        blurRadius: _is3dView ? 12 : 8,
                                        offset: Offset(0, _is3dView ? 6 : 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    isResolved
                                        ? Icons.check_rounded
                                        : Icons.warning_amber_rounded,
                                    color: pinColor,
                                    size: 15,
                                  ),
                                ),
                                if (_is3dView)
                                  Container(
                                    width: 3,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: pinColor,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // 3D Horizon atmospheric depth overlay at top when 3D view is enabled
          if (_is3dView)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 90,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        (_mode == MapViewMode.hybrid
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFE2E8F0))
                            .withValues(alpha: 0.65),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // Top-left floating 2-Mode Map Switcher pill (Hybrid / Street)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ModePillButton(
                              label: 'Hybrid',
                              icon: Icons.satellite_alt_rounded,
                              selected: _mode == MapViewMode.hybrid,
                              onTap: () =>
                                  setState(() => _mode = MapViewMode.hybrid),
                            ),
                            const SizedBox(width: 4),
                            _ModePillButton(
                              label: 'Street',
                              icon: Icons.map_outlined,
                              selected: _mode == MapViewMode.street,
                              onTap: () =>
                                  setState(() => _mode = MapViewMode.street),
                            ),
                            const SizedBox(width: 4),
                            _ModePillButton(
                              label: '3D',
                              icon: Icons.view_in_ar_rounded,
                              selected: _is3dView,
                              onTap: _toggle3dView,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width - 84,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Wrap(
                          spacing: 7,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_city_rounded,
                                  size: 13,
                                  color: AppColors.primaryOrange,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Roxas, Oriental Mindoro',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ],
                            ),
                            _RoadKeyDot(
                              color: AppColors.primaryOrange,
                              label: 'Major',
                            ),
                            const _RoadKeyDot(
                              color: Color(0xFFF59E0B),
                              label: 'Minor',
                            ),
                            const _RoadKeyDot(
                              color: Color(0xFF64748B),
                              label: 'Streets',
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_pinLocationMode) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A73E8),
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Text(
                          'Tap anywhere on map to pin your location',
                          style: GoogleFonts.inter(
                            color: AppColors.pureWhite,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Right-side Zoom, 3D Rotate, Pin My Location & Google Maps-style Center My Location controls
          Positioned(
            right: 16,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_is3dView) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MapControlBtn(
                        icon: Icons.rotate_left_rounded,
                        tooltip: 'Rotate 3D left',
                        onTap: () => _rotateBy(-30),
                      ),
                      const SizedBox(width: 6),
                      _MapControlBtn(
                        icon: Icons.rotate_right_rounded,
                        tooltip: 'Rotate 3D right',
                        onTap: () => _rotateBy(30),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                _MapControlBtn(
                  icon: Icons.view_in_ar_rounded,
                  tooltip: _is3dView ? 'Switch to 2D view' : 'Switch to 3D view',
                  active: _is3dView,
                  activeColor: AppColors.primaryOrange,
                  onTap: _toggle3dView,
                ),
                const SizedBox(height: 8),
                _MapControlBtn(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom in',
                  onTap: () => _zoomBy(1.0),
                ),
                const SizedBox(height: 8),
                _MapControlBtn(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom out',
                  onTap: () => _zoomBy(-1.0),
                ),
                const SizedBox(height: 12),
                // Pin My Location toggle button
                _MapControlBtn(
                  icon: Icons.push_pin_rounded,
                  tooltip: 'Pin my location on map',
                  active: _pinLocationMode,
                  activeColor: const Color(0xFF1A73E8),
                  onTap: () {
                    setState(() => _pinLocationMode = !_pinLocationMode);
                  },
                ),
                const SizedBox(height: 10),
                // Google Maps-style circular "Center My Location" FAB
                Material(
                  color: AppColors.pureWhite,
                  elevation: 5,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _centerAndPinMyLocation,
                    child: SizedBox(
                      width: 50,
                      height: 50,
                      child: Center(
                        child: _locating
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.3,
                                  color: Color(0xFF1A73E8),
                                ),
                              )
                            : Icon(
                                Icons.my_location_rounded,
                                color: _userLocation != null
                                    ? const Color(0xFF1A73E8)
                                    : AppColors.charcoal,
                                size: 24,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Floating #FF5A1F Report Road Damage camera button
          Positioned(
            left: 16,
            right: 82,
            bottom: 20,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ElevatedButton.icon(
                onPressed:
                    _startingCameraReport ? null : _startRoadDamageReportFlow,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  foregroundColor: AppColors.pureWhite,
                  elevation: 5,
                  padding: EdgeInsets.symmetric(
                    horizontal: MediaQuery.sizeOf(context).width < 390 ? 14 : 18,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                icon: _startingCameraReport
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.pureWhite,
                        ),
                      )
                    : const Icon(Icons.add_a_photo_rounded, size: 20),
                label: Text(
                  MediaQuery.sizeOf(context).width < 360
                      ? 'Report Road'
                      : 'Report Road Damage',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _CapturedPhotoData = ({
  XFile file,
  Uint8List bytes,
  LatLng location,
  double? accuracyMeters,
  DateTime timestamp,
});

typedef _GpsRefreshData = ({
  LatLng? location,
  double? accuracyMeters,
});

class _RoadDamageReportSheet extends StatefulWidget {
  final XFile initialPhoto;
  final Uint8List initialPhotoBytes;
  final LatLng initialLocation;
  final double? initialAccuracyMeters;
  final DateTime initialTimestamp;
  final Future<_CapturedPhotoData?> Function() onRetakePhoto;
  final Future<_GpsRefreshData> Function() onRelockGps;

  const _RoadDamageReportSheet({
    required this.initialPhoto,
    required this.initialPhotoBytes,
    required this.initialLocation,
    this.initialAccuracyMeters,
    required this.initialTimestamp,
    required this.onRetakePhoto,
    required this.onRelockGps,
  });

  @override
  State<_RoadDamageReportSheet> createState() => _RoadDamageReportSheetState();
}

class _RoadDamageReportSheetState extends State<_RoadDamageReportSheet> {
  final _formKey = GlobalKey<FormState>();
  final _lengthCtrl = TextEditingController();
  final _widthCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late XFile _photoFile;
  late Uint8List _photoBytes;
  late LatLng _exactLocation;
  double? _accuracyMeters;
  late DateTime _capturedAt;

  bool _photoConfirmed = true;
  bool _showAllDistresses = false;
  bool _submitting = false;
  bool _relockingGps = false;
  String? _errorText;

  String _selectedRoadType = RoadDamageCatalog.concreteRoad;
  late String _selectedDamageType;
  late String _selectedDistressType;

  @override
  void initState() {
    super.initState();
    _photoFile = widget.initialPhoto;
    _photoBytes = widget.initialPhotoBytes;
    _exactLocation = widget.initialLocation;
    _accuracyMeters = widget.initialAccuracyMeters;
    _capturedAt = widget.initialTimestamp;

    _selectedDamageType =
        RoadDamageCatalog.defectsForRoadType(_selectedRoadType).first;
    _selectedDistressType = RoadDamageCatalog.recommendedDistressesFor(
      _selectedDamageType,
      roadType: _selectedRoadType,
    ).first;

    _lengthCtrl.addListener(_onDimensionChanged);
    _widthCtrl.addListener(_onDimensionChanged);
  }

  void _onDimensionChanged() {
    if (mounted) setState(() {});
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

  double get _numericMeasureValue {
    final l = double.tryParse(_lengthCtrl.text.trim()) ?? 0;
    final w = double.tryParse(_widthCtrl.text.trim()) ?? 0;
    if (l > 0 && w > 0) {
      return (l * w) >= l && (l * w) >= w ? (l * w) : (l > w ? l : w);
    }
    if (l > 0) return l;
    if (w > 0) return w;
    return 0;
  }

  String get _computedQuantitySummary {
    final l = double.tryParse(_lengthCtrl.text.trim());
    final w = double.tryParse(_widthCtrl.text.trim());
    if (l != null && l > 0 && w != null && w > 0) {
      final area = l * w;
      return 'L: ${l.toStringAsFixed(2)} m × W: ${w.toStringAsFixed(2)} m (${area.toStringAsFixed(2)} sq.m)';
    }
    if (l != null && l > 0) {
      return 'Length: ${l.toStringAsFixed(2)} m';
    }
    if (w != null && w > 0) {
      return 'Width: ${w.toStringAsFixed(2)} m';
    }
    return '';
  }

  Future<void> _handleRetake() async {
    final next = await widget.onRetakePhoto();
    if (next == null || !mounted) return;
    setState(() {
      _photoFile = next.file;
      _photoBytes = next.bytes;
      _exactLocation = next.location;
      _accuracyMeters = next.accuracyMeters;
      _capturedAt = next.timestamp;
      _photoConfirmed = true;
    });
  }

  Future<void> _handleRelockGps() async {
    if (_relockingGps) return;
    setState(() => _relockingGps = true);
    try {
      final res = await widget.onRelockGps();
      if (!mounted) return;
      if (res.location != null) {
        setState(() {
          _exactLocation = res.location!;
          _accuracyMeters = res.accuracyMeters;
          _capturedAt = DateTime.now();
        });
      }
    } finally {
      if (mounted) setState(() => _relockingGps = false);
    }
  }

  Future<void> _submitRoadDamageReport() async {
    if (!_photoConfirmed) {
      setState(() => _errorText = 'Please confirm the captured road photo first.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final quantitySummary = _computedQuantitySummary;
    if (quantitySummary.isEmpty) {
      setState(() {
        _errorText =
            'Please enter the distress measurement (Length and/or Width in meters).';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final uploadedUrl = await ApiClient.instance.uploadImage(_photoFile);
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
        latitude: _exactLocation.latitude,
        longitude: _exactLocation.longitude,
        photoUrl: uploadedUrl,
        roadType: _selectedRoadType,
        damageType: _selectedDamageType,
        distressType: _selectedDistressType,
        quantityMeasure: quantitySummary,
        measureValue: _numericMeasureValue,
        capturedAt: _capturedAt,
      );

      if (!mounted) return;
      Navigator.of(context).pop(incident);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timestampFormatted =
        DateFormat('MMM d, yyyy · hh:mm:ss a').format(_capturedAt.toLocal());

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.65,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.subtleBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.primaryOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.add_road_rounded,
                        color: AppColors.primaryOrange,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Report Road Damage',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            'Confirm photo, road surface, distress & measurement',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.subtleBorder),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_errorText != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.statusRejectedBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: AppColors.statusRejected,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorText!,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      color: AppColors.statusRejected,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // 1. Captured Camera Photo + Confirm / Retake Controls
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Stack(
                            children: [
                              Image.memory(
                                _photoBytes,
                                height: 210,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: ElevatedButton.icon(
                                  onPressed: _submitting ? null : _handleRetake,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        Colors.black.withValues(alpha: 0.72),
                                    foregroundColor: AppColors.pureWhite,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.camera_alt_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Retake Photo',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                bottom: 10,
                                child: GestureDetector(
                                  onTap: () => setState(
                                    () => _photoConfirmed = !_photoConfirmed,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _photoConfirmed
                                          ? AppColors.statusResolved
                                          : Colors.black.withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _photoConfirmed
                                              ? Icons.check_circle_rounded
                                              : Icons.radio_button_unchecked,
                                          color: AppColors.pureWhite,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _photoConfirmed
                                              ? 'Photo Confirmed'
                                              : 'Tap to Confirm Photo',
                                          style: GoogleFonts.inter(
                                            color: AppColors.pureWhite,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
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
                        const SizedBox(height: 12),

                        // 2. Exact GPS Location & Timestamp Card directly under the photo
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.softOffWhite,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.subtleBorder),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.my_location_rounded,
                                    color: AppColors.primaryOrange,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Exact GPS: ${_exactLocation.latitude.toStringAsFixed(6)}, ${_exactLocation.longitude.toStringAsFixed(6)}',
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryOrange
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      _accuracyMeters != null
                                          ? '±${_accuracyMeters!.round()} m'
                                          : 'Locked',
                                      style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryOrange,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.access_time_filled_rounded,
                                    color: AppColors.mutedSlate,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Timestamp: $timestampFormatted',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.mutedSlate,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: _relockingGps ? null : _handleRelockGps,
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: Icon(
                                      _relockingGps
                                          ? Icons.hourglass_top_rounded
                                          : Icons.gps_fixed_rounded,
                                      size: 14,
                                      color: AppColors.primaryOrange,
                                    ),
                                    label: Text(
                                      _relockingGps ? 'Locking...' : 'Re-lock GPS',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryOrange,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Synchronized Road Damage Choices (shared with My Report -> + New Report)
                        RoadDamageClassificationSection(
                          selectedRoadType: _selectedRoadType,
                          selectedDamageType: _selectedDamageType,
                          selectedDistressType: _selectedDistressType,
                          showAllDistresses: _showAllDistresses,
                          lengthCtrl: _lengthCtrl,
                          widthCtrl: _widthCtrl,
                          notesCtrl: _notesCtrl,
                          computedQuantitySummary: _computedQuantitySummary,
                          onRoadTypeChanged: _selectRoadType,
                          onDamageTypeChanged: _selectDamageType,
                          onDistressTypeChanged: (d) =>
                              setState(() => _selectedDistressType = d),
                          onToggleShowAllDistresses: () => setState(
                            () => _showAllDistresses = !_showAllDistresses,
                          ),
                        ),
                        const SizedBox(height: 22),
                        PrimaryButton(
                          label: 'Submit Road Damage Report',
                          icon: Icons.send_rounded,
                          loading: _submitting,
                          onPressed: _submitRoadDamageReport,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _DetailChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryOrange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryOrange),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryOrange,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModePillButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 11 : 16,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryOrange : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: compact ? 15 : 16,
              color: selected ? AppColors.pureWhite : AppColors.charcoal,
            ),
            SizedBox(width: compact ? 4 : 6),
            Text(
              label,
              style: GoogleFonts.inter(
                color: selected ? AppColors.pureWhite : AppColors.charcoal,
                fontWeight: FontWeight.w700,
                fontSize: compact ? 12 : 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoadKeyDot extends StatelessWidget {
  final Color color;
  final String label;

  const _RoadKeyDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 3.5,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppColors.mutedSlate,
          ),
        ),
      ],
    );
  }
}

class _MapControlBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool active;
  final Color? activeColor;

  const _MapControlBtn({
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.active = false,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? (activeColor ?? AppColors.primaryOrange) : AppColors.pureWhite;
    final fg = active ? AppColors.pureWhite : AppColors.charcoal;
    final btn = Material(
      color: bg,
      elevation: 3,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: fg, size: 21),
        ),
      ),
    );
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}
