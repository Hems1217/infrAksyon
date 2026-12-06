import '../models/alert_model.dart';
import '../models/incident_model.dart';
import '../models/notification_model.dart';
import '../models/user_model.dart';
import 'api_client.dart';

class IncidentService {
  IncidentService._();
  static final IncidentService instance = IncidentService._();

  final ApiClient _api = ApiClient.instance;

  Future<List<IncidentModel>> fetchLiveIncidents() async {
    final res = await _api.get('/incidents/live', auth: false);
    final list = (res['incidents'] as List<dynamic>? ?? []);
    return list
        .map((e) => IncidentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<IncidentModel>> fetchMyIncidents() async {
    final res = await _api.get('/incidents/mine');
    final list = (res['incidents'] as List<dynamic>? ?? []);
    return list
        .map((e) => IncidentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<IncidentModel>> fetchAdminIncidents() async {
    final res = await _api.get('/incidents/admin');
    final list = (res['incidents'] as List<dynamic>? ?? []);
    return list
        .map((e) => IncidentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<IncidentModel> createIncident({
    required String category,
    required String description,
    required double latitude,
    required double longitude,
    String? photoUrl,
    String? roadType,
    String? damageType,
    String? distressType,
    String? quantityMeasure,
    double? measureValue,
    DateTime? capturedAt,
  }) async {
    final res = await _api.post(
      '/incidents',
      body: {
        'category': category,
        'description': description.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'photo_url': photoUrl,
        'road_type': ?roadType,
        'damage_type': ?damageType,
        'distress_type': ?distressType,
        'quantity_measure': ?quantityMeasure,
        'measure_value': ?measureValue,
        if (capturedAt != null) 'captured_at': capturedAt.toUtc().toIso8601String(),
      },
    );
    return IncidentModel.fromJson(res['incident'] as Map<String, dynamic>);
  }

  Future<IncidentModel> updateIncidentAdmin({
    required String id,
    required String status,
    String? adminNote,
    double? measureValue,
    double? tvScore,
    double? rfScore,
    double? caScore,
    double? eiScore,
    String? priorityCategory,
  }) async {
    final res = await _api.patch(
      '/incidents/$id/status',
      body: {
        'status': status,
        'admin_note': adminNote,
        'measure_value': ?measureValue,
        'tv_score': ?tvScore,
        'rf_score': ?rfScore,
        'ca_score': ?caScore,
        'ei_score': ?eiScore,
        'priority_category': ?priorityCategory,
      },
    );
    return IncidentModel.fromJson(res['incident'] as Map<String, dynamic>);
  }

  Future<List<AlertModel>> fetchAlerts() async {
    final res = await _api.get('/alerts', auth: false);
    final list = (res['alerts'] as List<dynamic>? ?? []);
    return list
        .map((e) => AlertModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<NotificationModel>> fetchNotifications() async {
    final res = await _api.get('/notifications');
    final list = (res['notifications'] as List<dynamic>? ?? []);
    return list
        .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> markNotificationRead(String id) async {
    await _api.patch('/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _api.patch('/notifications/all/read');
  }

  Future<List<UserModel>> fetchAdminUsers() async {
    final res = await _api.get('/admin/users');
    final list = (res['users'] as List<dynamic>? ?? []);
    return list
        .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<UserModel> updateAdminUserStatus({
    required String id,
    required String status,
  }) async {
    final res = await _api.patch(
      '/admin/users/$id/status',
      body: {'status': status},
    );
    return UserModel.fromJson(res['user'] as Map<String, dynamic>);
  }
}
