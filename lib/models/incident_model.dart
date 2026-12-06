import 'dart:math' as math;

class IncidentModel {
  final String id;
  final String reporterUid;
  final String reporterName;
  final String reporterBarangay;
  final String category;
  final String? roadType;
  final String? damageType;
  final String? distressType;
  final String? quantityMeasure;
  final double? measureValue;
  final double? weightFactor;
  final double? sdwf;
  final double? vci;
  final double tvScore;
  final double rfScore;
  final double caScore;
  final double eiScore;
  final double? priorityScore;
  final String priorityCategory;
  final DateTime? capturedAt;
  final String description;
  final String? photoUrl;
  final double latitude;
  final double longitude;
  final String status; // pending | verified | rejected | resolved
  final String? adminNote;
  final DateTime? createdAt;

  const IncidentModel({
    required this.id,
    required this.reporterUid,
    required this.reporterName,
    required this.reporterBarangay,
    required this.category,
    this.roadType,
    this.damageType,
    this.distressType,
    this.quantityMeasure,
    this.measureValue,
    this.weightFactor,
    this.sdwf,
    this.vci,
    this.tvScore = 50,
    this.rfScore = 50,
    this.caScore = 50,
    this.eiScore = 50,
    this.priorityScore,
    this.priorityCategory = 'For Monitoring',
    this.capturedAt,
    required this.description,
    this.photoUrl,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.adminNote,
    this.createdAt,
  });

  String get shortCategory {
    if (damageType != null && damageType!.trim().isNotEmpty) {
      return damageType!;
    }
    switch (category) {
      case 'Damaged Road / Pothole':
        return 'Pothole';
      case 'Broken Streetlight':
        return 'Streetlight';
      case 'Clogged Drainage':
        return 'Drainage';
      case 'Damaged Bridge / Sidewalk':
        return 'Sidewalk';
      case 'Leaking Water Pipe':
        return 'Water Pipe';
      case 'Leaning Utility Post / Cable':
        return 'Utility Post';
      default:
        return 'Facility';
    }
  }

  factory IncidentModel.fromJson(Map<String, dynamic> json) {
    return IncidentModel(
      id: (json['id'] ?? '').toString(),
      reporterUid: (json['reporter_uid'] ?? '').toString(),
      reporterName: (json['reporter_name'] ?? '').toString(),
      reporterBarangay: (json['reporter_barangay'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      roadType: json['road_type']?.toString(),
      damageType: json['damage_type']?.toString(),
      distressType: json['distress_type']?.toString(),
      quantityMeasure: json['quantity_measure']?.toString(),
      measureValue: (json['measure_value'] as num?)?.toDouble(),
      weightFactor: (json['weight_factor'] as num?)?.toDouble(),
      sdwf: (json['sdwf'] as num?)?.toDouble(),
      vci: (json['vci'] as num?)?.toDouble(),
      tvScore: (json['tv_score'] as num?)?.toDouble() ?? 50,
      rfScore: (json['rf_score'] as num?)?.toDouble() ?? 50,
      caScore: (json['ca_score'] as num?)?.toDouble() ?? 50,
      eiScore: (json['ei_score'] as num?)?.toDouble() ?? 50,
      priorityScore: (json['priority_score'] as num?)?.toDouble(),
      priorityCategory:
          (json['priority_category'] ?? 'For Monitoring').toString(),
      capturedAt: json['captured_at'] != null
          ? DateTime.tryParse(json['captured_at'].toString())
          : null,
      description: (json['description'] ?? '').toString(),
      photoUrl: json['photo_url']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 12.5835,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 121.5152,
      status: (json['status'] ?? 'pending').toString(),
      adminNote: json['admin_note']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class RoadPriorityResult {
  final double measureValue;
  final double weightFactor;
  final double sdwf;
  final double vci;
  final double tvScore;
  final double rfScore;
  final double caScore;
  final double eiScore;
  final double priorityScore;
  final String priorityCategory;

  const RoadPriorityResult({
    required this.measureValue,
    required this.weightFactor,
    required this.sdwf,
    required this.vci,
    required this.tvScore,
    required this.rfScore,
    required this.caScore,
    required this.eiScore,
    required this.priorityScore,
    required this.priorityCategory,
  });
}

/// Structured options and VCI + Prioritization Formula calculator
/// matching the 3 reference formula & weight-factor tables.
class RoadDamageCatalog {
  static const String concreteRoad = 'Concrete Road';
  static const String asphaltRoad = 'Asphalt Road';

  static const String catImmediateAction = 'Immediate Action';
  static const String catFieldInspection = 'For Field Inspection';
  static const String catMonitoring = 'For Monitoring';

  static const List<String> priorityCategories = [
    catImmediateAction,
    catFieldInspection,
    catMonitoring,
  ];

  static const List<String> roadTypes = [
    concreteRoad,
    asphaltRoad,
  ];

  /// Concrete Road primary defect choices
  static const List<String> concreteDefects = [
    'Cracking',
    'Spalling',
    'Faulting',
    'Shattered Slab',
    'Scaling',
  ];

  /// Asphalt Road primary defect choices
  static const List<String> asphaltDefects = [
    'Cracking',
    'Potholes',
    'Rutting',
  ];

  /// Picture 2 (Top Table): Asphalt VCI Distress Weight Factors
  static const Map<String, double> asphaltWeightFactors = {
    'Cracking-Crocodile -Narrow': 3.5,
    'Cracking- Crocodile-Wide': 5.9,
    'Cracking-Transverse-Wide': 5.5,
    'Cracking-Transverse-Narrow': 3.3,
    'Edge Break (large)': 1.25,
    'Edge Break (medium)': 0.82,
    'Edge Break (small)': 0.41,
    'Patching': 1.25,
    'Potholes': 0.36,
    'Surface Failure': 0.18,
    'Rutting': 4.0,
    'Wearing Surface-Minor': 0.55,
    'Wearing Surface-Severe': 1.2,
  };

  /// Picture 2 (Bottom Table): Distress weight factors for Concrete VCI
  static const Map<String, double> concreteWeightFactors = {
    'Cracking-Multiple -Narrow': 3.6,
    'Cracking-Transverse-Wide': 5.5,
    'Cracking-Transverse-Narrow': 3.5,
    'Spalling (spalling severity)': 3.0,
    'Faulting (faulting severity)': 4.2,
    'Shattered Slab': 1.36,
    'Scaling-Severe': 1.2,
    'Scaling-Minor': 0.55,
    'Joint Failure Deterioration': 0.13,
  };

  static const List<String> allDistresses = [
    'Cracking-Crocodile -Narrow',
    'Cracking- Crocodile-Wide',
    'Cracking-Transverse-Wide',
    'Cracking-Transverse-Narrow',
    'Edge Break (large)',
    'Edge Break (medium)',
    'Edge Break (small)',
    'Patching',
    'Potholes',
    'Surface Failure',
    'Rutting',
    'Wearing Surface-Minor',
    'Wearing Surface-Severe',
  ];

  static List<String> allDistressesForRoadType(String roadType) {
    if (roadType == concreteRoad) {
      return [
        ...concreteWeightFactors.keys,
        ...asphaltWeightFactors.keys.where(
          (k) => !concreteWeightFactors.containsKey(k),
        ),
      ];
    }
    return allDistresses;
  }

  static List<String> defectsForRoadType(String roadType) {
    return roadType == asphaltRoad ? asphaltDefects : concreteDefects;
  }

  static List<String> recommendedDistressesFor(
    String defect, {
    String roadType = asphaltRoad,
  }) {
    final isConcrete = roadType == concreteRoad;
    switch (defect) {
      case 'Cracking':
        if (isConcrete) {
          return const [
            'Cracking-Multiple -Narrow',
            'Cracking-Transverse-Wide',
            'Cracking-Transverse-Narrow',
            'Cracking-Crocodile -Narrow',
            'Cracking- Crocodile-Wide',
          ];
        }
        return const [
          'Cracking-Crocodile -Narrow',
          'Cracking- Crocodile-Wide',
          'Cracking-Transverse-Wide',
          'Cracking-Transverse-Narrow',
        ];
      case 'Spalling':
        return const [
          'Spalling (spalling severity)',
          'Joint Failure Deterioration',
          'Edge Break (small)',
          'Edge Break (medium)',
          'Edge Break (large)',
        ];
      case 'Faulting':
        return const [
          'Faulting (faulting severity)',
          'Joint Failure Deterioration',
          'Edge Break (medium)',
          'Edge Break (large)',
        ];
      case 'Shattered Slab':
        return const [
          'Shattered Slab',
          'Surface Failure',
          'Cracking-Transverse-Wide',
        ];
      case 'Scaling':
        return const [
          'Scaling-Severe',
          'Scaling-Minor',
          'Wearing Surface-Minor',
          'Wearing Surface-Severe',
        ];
      case 'Potholes':
        return const [
          'Potholes',
          'Patching',
          'Surface Failure',
          'Edge Break (small)',
          'Edge Break (medium)',
          'Edge Break (large)',
        ];
      case 'Rutting':
        return const [
          'Rutting',
          'Surface Failure',
          'Wearing Surface-Minor',
          'Wearing Surface-Severe',
        ];
      default:
        return allDistressesForRoadType(roadType);
    }
  }

  static double weightFactorFor({
    required String roadType,
    required String distressType,
    String? damageType,
  }) {
    final isConcrete = roadType == concreteRoad;
    if (isConcrete && concreteWeightFactors.containsKey(distressType)) {
      return concreteWeightFactors[distressType]!;
    }
    if (!isConcrete && asphaltWeightFactors.containsKey(distressType)) {
      return asphaltWeightFactors[distressType]!;
    }
    if (concreteWeightFactors.containsKey(distressType)) {
      return concreteWeightFactors[distressType]!;
    }
    if (asphaltWeightFactors.containsKey(distressType)) {
      return asphaltWeightFactors[distressType]!;
    }
    switch (damageType) {
      case 'Spalling':
        return 3.0;
      case 'Faulting':
        return 4.2;
      case 'Shattered Slab':
        return 1.36;
      case 'Scaling':
        return 1.2;
      case 'Rutting':
        return 4.0;
      case 'Potholes':
        return 0.36;
      case 'Cracking':
        return 3.5;
      default:
        return 1.0;
    }
  }

  /// Picture 3: VCI = max(0, 100 * (1 - sqrt(1 - ((100 - min(300, SDwf)/3)/100)^2)))
  static double computeVci(double sdwf) {
    final capped = math.min(300.0, math.max(0.0, sdwf));
    final ratio = ((100.0 - (capped / 3.0)) / 100.0).clamp(0.0, 1.0);
    final insideSqrt = (1.0 - (ratio * ratio)).clamp(0.0, 1.0);
    final vci = math.max(0.0, 100.0 * (1.0 - math.sqrt(insideSqrt)));
    return double.parse(vci.toStringAsFixed(2));
  }

  static String classifyPriority(double p) {
    if (p >= 70.0) return catImmediateAction;
    if (p >= 40.0) return catFieldInspection;
    return catMonitoring;
  }

  /// Combines Picture 2 (SDwf), Picture 3 (VCI), and Picture 1 (P)
  static RoadPriorityResult evaluate({
    required String roadType,
    required String damageType,
    required String distressType,
    required double measureValue,
    double? tvScore,
    double? rfScore,
    double? caScore,
    double? eiScore,
  }) {
    final m = math.max(0.1, measureValue);
    final wf = weightFactorFor(
      roadType: roadType,
      distressType: distressType,
      damageType: damageType,
    );
    final sdwf = double.parse((m * wf).toStringAsFixed(2));
    final vci = computeVci(sdwf);
    final severity = double.parse((100.0 - vci).toStringAsFixed(2));

    final tv = (tvScore ?? severity).clamp(0.0, 100.0);
    final rf = (rfScore ?? severity).clamp(0.0, 100.0);
    final ca = (caScore ?? severity).clamp(0.0, 100.0);
    final ei = (eiScore ?? severity).clamp(0.0, 100.0);

    // Picture 1: P = 0.30(100 - VCI) + 0.25(TV) + 0.15(RF) + 0.15(CA) + 0.15(EI)
    final p = (0.30 * (100.0 - vci) +
            0.25 * tv +
            0.15 * rf +
            0.15 * ca +
            0.15 * ei)
        .clamp(0.0, 100.0);
    final roundedP = double.parse(p.toStringAsFixed(2));

    return RoadPriorityResult(
      measureValue: double.parse(m.toStringAsFixed(2)),
      weightFactor: wf,
      sdwf: sdwf,
      vci: vci,
      tvScore: double.parse(tv.toStringAsFixed(2)),
      rfScore: double.parse(rf.toStringAsFixed(2)),
      caScore: double.parse(ca.toStringAsFixed(2)),
      eiScore: double.parse(ei.toStringAsFixed(2)),
      priorityScore: roundedP,
      priorityCategory: classifyPriority(roundedP),
    );
  }
}

class InfrastructureCategory {
  final String label;
  final String subtitle;
  final String iconKey;

  const InfrastructureCategory({
    required this.label,
    required this.subtitle,
    required this.iconKey,
  });

  static const List<InfrastructureCategory> all = [
    InfrastructureCategory(
      label: 'Damaged Road / Pothole',
      subtitle: 'Cracks, sinkholes, uneven pavement',
      iconKey: 'road',
    ),
    InfrastructureCategory(
      label: 'Broken Streetlight',
      subtitle: 'Outages, flickering or damaged lamp posts',
      iconKey: 'light',
    ),
    InfrastructureCategory(
      label: 'Clogged Drainage',
      subtitle: 'Blocked canals, culverts & street flooding',
      iconKey: 'drainage',
    ),
    InfrastructureCategory(
      label: 'Damaged Bridge / Sidewalk',
      subtitle: 'Broken walkways, railings or footbridges',
      iconKey: 'bridge',
    ),
    InfrastructureCategory(
      label: 'Leaking Water Pipe',
      subtitle: 'Burst mains or continuous water seepage',
      iconKey: 'water',
    ),
    InfrastructureCategory(
      label: 'Leaning Utility Post / Cable',
      subtitle: 'Tilted poles or sagging overhead wires',
      iconKey: 'pole',
    ),
    InfrastructureCategory(
      label: 'Other Public Facility',
      subtitle: 'Markets, waiting sheds, parks & signage',
      iconKey: 'other',
    ),
  ];
}
