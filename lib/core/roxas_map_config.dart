import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'app_theme.dart';

class RoxasRoadSegment {
  /// 1 = Major (National Highway), 2 = Minor (Provincial/Collector), 3 = Street / Barangay Road
  final int tier;
  final String? name;
  final List<LatLng> points;

  const RoxasRoadSegment({
    required this.tier,
    this.name,
    required this.points,
  });
}

/// Official geographic bounds, inverse municipality mask, and road network of
/// Municipality of Roxas, Oriental Mindoro (Region IV-B MIMAROPA).
class RoxasMapConfig {
  static const String municipalityTitle = 'Roxas, Oriental Mindoro';

  /// Center framing the full Municipality of Roxas road network
  static const LatLng municipalCenter = LatLng(12.6080, 121.4820);

  /// Poblacion / Paclasan civic center
  static const LatLng poblacionCenter = LatLng(12.5835, 121.5152);

  /// Strict bounding box enclosing all 20 barangays of Roxas, Oriental Mindoro
  static const double southLat = 12.5560;
  static const double northLat = 12.6860;
  static const double westLng = 121.3760;
  static const double eastLng = 121.5660;

  static final LatLngBounds bounds = LatLngBounds(
    const LatLng(southLat, westLng),
    const LatLng(northLat, eastLng),
  );

  static const double minZoom = 12.0;
  static const double maxZoom = 18.5;
  static const double defaultZoom = 12.6;

  /// Outer world/region rectangle used with `holePointsList: [municipalBoundary]`
  /// to completely mask out neighboring municipalities (Bongabong, Mansalay, etc.).
  static const List<LatLng> outerMaskRectangle = [
    LatLng(10.0, 118.0),
    LatLng(10.0, 125.0),
    LatLng(15.0, 125.0),
    LatLng(15.0, 118.0),
  ];

  /// Municipal boundary outline traced from the 1:25,000 Official Road Network Map
  static const List<LatLng> municipalBoundary = [
    LatLng(12.6690, 121.3920),
    LatLng(12.6770, 121.4020),
    LatLng(12.6660, 121.4210),
    LatLng(12.6550, 121.4450),
    LatLng(12.6480, 121.4660),
    LatLng(12.6330, 121.4880),
    LatLng(12.6250, 121.5080),
    LatLng(12.6170, 121.5310),
    LatLng(12.6150, 121.5515),
    LatLng(12.6060, 121.5530),
    LatLng(12.5990, 121.5360),
    LatLng(12.5880, 121.5250),
    LatLng(12.5760, 121.5150),
    LatLng(12.5670, 121.5070),
    LatLng(12.5700, 121.4940),
    LatLng(12.5810, 121.4810),
    LatLng(12.5960, 121.4660),
    LatLng(12.6110, 121.4540),
    LatLng(12.6280, 121.4360),
    LatLng(12.6330, 121.4150),
    LatLng(12.6160, 121.3940),
    LatLng(12.6180, 121.3840),
    LatLng(12.6370, 121.3910),
    LatLng(12.6540, 121.3950),
    LatLng(12.6640, 121.3840),
    LatLng(12.6690, 121.3920),
  ];

  static const List<String> barangays = [
    'Bagumbayan',
    'Cantil',
    'Dangay',
    'Happy Valley',
    'Libertad',
    'Libtong',
    'Little Tanauan',
    'Mabuhay',
    'Maraska',
    'Odiong',
    'Paclasan',
    'San Aquilino',
    'San Isidro',
    'San Jose',
    'San Mariano',
    'San Miguel',
    'San Rafael',
    'San Vicente',
    'Uyao',
    'Victoria',
  ];

  static List<RoxasRoadSegment>? _cachedRoads;

  static Future<List<RoxasRoadSegment>> loadRoadNetwork() async {
    if (_cachedRoads != null) return _cachedRoads!;
    try {
      final raw =
          await rootBundle.loadString('assets/data/roxas_road_network.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final roadsJson = decoded['roads'] as List<dynamic>? ?? [];
      _cachedRoads = roadsJson.map((item) {
        final map = item as Map<String, dynamic>;
        final pts = (map['p'] as List<dynamic>)
            .map(
              (pair) => LatLng(
                ((pair as List<dynamic>)[0] as num).toDouble(),
                (pair[1] as num).toDouble(),
              ),
            )
            .toList();
        return RoxasRoadSegment(
          tier: (map['t'] as num?)?.toInt() ?? 3,
          name: map['n']?.toString(),
          points: pts,
        );
      }).toList();
      return _cachedRoads!;
    } catch (_) {
      return const [];
    }
  }

  /// Renders all Major Roads, Minor Roads, and Streets strictly inside Roxas, Oriental Mindoro.
  static List<Polyline> buildRoadPolylines(
    List<RoxasRoadSegment> roads, {
    required bool isHybrid,
  }) {
    if (roads.isEmpty) return const [];
    final streetColor = isHybrid
        ? Colors.white.withValues(alpha: 0.78)
        : const Color(0xFF475569).withValues(alpha: 0.85);
    const minorColor = Color(0xFFF59E0B);
    const majorColor = AppColors.primaryOrange;

    final streets = <Polyline>[];
    final minors = <Polyline>[];
    final majors = <Polyline>[];

    for (final r in roads) {
      if (r.tier == 1) {
        majors.add(
          Polyline(
            points: r.points,
            color: const Color(0xFF1E293B).withValues(alpha: 0.65),
            strokeWidth: 5.5,
          ),
        );
        majors.add(
          Polyline(
            points: r.points,
            color: majorColor,
            strokeWidth: 3.4,
          ),
        );
      } else if (r.tier == 2) {
        minors.add(
          Polyline(
            points: r.points,
            color: const Color(0xFF1E293B).withValues(alpha: 0.45),
            strokeWidth: 4.0,
          ),
        );
        minors.add(
          Polyline(
            points: r.points,
            color: minorColor,
            strokeWidth: 2.4,
          ),
        );
      } else {
        streets.add(
          Polyline(
            points: r.points,
            color: streetColor,
            strokeWidth: isHybrid ? 1.5 : 1.35,
          ),
        );
      }
    }

    return [...streets, ...minors, ...majors];
  }

  /// Base tile layers for Hybrid satellite and Street views, capped at
  /// maxNativeZoom 18 for Esri imagery so zooming fully in upscales cleanly
  /// instead of requesting unavailable zoom-19 placeholder tiles.
  static List<TileLayer> buildBaseTileLayers({required bool isHybrid}) {
    if (!isHybrid) {
      return [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.infraksyon.app',
          maxNativeZoom: 19,
        ),
      ];
    }
    return [
      TileLayer(
        urlTemplate:
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
        userAgentPackageName: 'com.infraksyon.app',
        maxNativeZoom: 18,
      ),
      TileLayer(
        urlTemplate:
            'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
        userAgentPackageName: 'com.infraksyon.app',
        maxNativeZoom: 17,
      ),
      TileLayer(
        urlTemplate:
            'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
        userAgentPackageName: 'com.infraksyon.app',
        maxNativeZoom: 17,
      ),
    ];
  }

  /// Opaque outer mask hiding all municipalities outside Roxas, Oriental Mindoro.
  static Polygon buildMunicipalityOnlyMask({bool isHybrid = false}) {
    return Polygon(
      points: outerMaskRectangle,
      holePointsList: const [municipalBoundary],
      color: isHybrid ? const Color(0xFF0F172A) : const Color(0xFFEEF2F7),
      borderColor: AppColors.primaryOrange,
      borderStrokeWidth: 2.6,
      disableHolesBorder: false,
    );
  }

  static bool isInsideRoxas(LatLng point) {
    return point.latitude >= southLat &&
        point.latitude <= northLat &&
        point.longitude >= westLng &&
        point.longitude <= eastLng;
  }

  static LatLng clampToRoxas(LatLng point) {
    return LatLng(
      point.latitude.clamp(southLat, northLat),
      point.longitude.clamp(westLng, eastLng),
    );
  }
}
