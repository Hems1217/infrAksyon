class AlertModel {
  final String id;
  final String title;
  final String message;
  final String severity;
  final String targetBarangay;
  final DateTime? createdAt;

  const AlertModel({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    required this.targetBarangay,
    this.createdAt,
  });

  factory AlertModel.fromJson(Map<String, dynamic> json) {
    return AlertModel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      severity: (json['severity'] ?? 'advisory').toString(),
      targetBarangay: (json['target_barangay'] ?? 'All Barangays').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}
