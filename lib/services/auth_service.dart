import '../models/user_model.dart';
import 'api_client.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final ApiClient _api = ApiClient.instance;

  Future<Map<String, dynamic>> checkServerHealth() async {
    return _api.get('/health', auth: false);
  }

  Future<UserModel?> restoreSession() async {
    final token = await _api.getToken();
    if (token == null || token.isEmpty) return null;
    try {
      final res = await _api.get('/auth/me');
      if (res['user'] is Map<String, dynamic>) {
        return UserModel.fromJson(res['user'] as Map<String, dynamic>);
      }
      return null;
    } catch (_) {
      await _api.clearToken();
      return null;
    }
  }

  Future<UserModel> fetchMe() async {
    final res = await _api.get('/auth/me');
    return UserModel.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post(
      '/auth/login',
      auth: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
    final token = (res['token'] ?? '').toString();
    if (token.isNotEmpty) {
      await _api.saveToken(token);
    }
    return UserModel.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<String?> sendEmailVerification(String email) async {
    final res = await _api.post(
      '/auth/send-email-verification',
      auth: false,
      body: {'email': email.trim()},
    );
    return res['devPreviewCode']?.toString();
  }

  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    await _api.post(
      '/auth/verify-email-code',
      auth: false,
      body: {
        'email': email.trim(),
        'code': code.trim(),
      },
    );
  }

  Future<UserModel> register({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    int? age,
    required String barangay,
    required String address,
    required String idType,
    String? idPhotoUrl,
    String? selfieUrl,
    String? otpCode,
  }) async {
    final res = await _api.post(
      '/auth/register',
      auth: false,
      body: {
        'email': email.trim(),
        'password': password,
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'age': ?age,
        'barangay': barangay.trim(),
        'address': address.trim(),
        'id_type': idType.trim(),
        'id_photo_url': idPhotoUrl,
        'selfie_url': selfieUrl,
        if (otpCode != null && otpCode.trim().isNotEmpty)
          'otp_code': otpCode.trim(),
      },
    );
    final token = (res['token'] ?? '').toString();
    if (token.isNotEmpty) {
      await _api.saveToken(token);
    }
    return UserModel.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<String?> forgotPassword(String email) async {
    final res = await _api.post(
      '/auth/forgot-password',
      auth: false,
      body: {'email': email.trim()},
    );
    return res['devPreviewCode']?.toString();
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _api.post(
      '/auth/reset-password',
      auth: false,
      body: {
        'email': email.trim(),
        'code': code.trim(),
        'new_password': newPassword,
      },
    );
  }

  Future<void> signOut() async {
    await _api.clearToken();
  }
}
