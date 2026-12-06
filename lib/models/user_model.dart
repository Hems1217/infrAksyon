class UserModel {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final int? age;
  final String barangay;
  final String address;
  final String idType;
  final String? idPhotoUrl;
  final String? selfieUrl;
  final String status; // pending | approved | rejected
  final String role; // resident | admin
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    this.age,
    required this.barangay,
    required this.address,
    required this.idType,
    this.idPhotoUrl,
    this.selfieUrl,
    required this.status,
    required this.role,
    this.createdAt,
  });

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : 'Resident';
  }

  bool get isApproved => status == 'approved';
  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      age: json['age'] != null ? int.tryParse(json['age'].toString()) : null,
      barangay: (json['barangay'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      idType: (json['id_type'] ?? '').toString(),
      idPhotoUrl: json['id_photo_url']?.toString(),
      selfieUrl: json['selfie_url']?.toString(),
      status: (json['status'] ?? 'pending').toString(),
      role: (json['role'] ?? 'resident').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}
