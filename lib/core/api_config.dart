import 'package:flutter/foundation.dart';

/// Central networking configuration supporting Local XAMPP, Android Emulator,
/// Physical LAN devices, and Railway Cloud Deployment.
///
/// Deploy to Railway:
///   `flutter build apk --release --dart-define=API_BASE_URL=https://<your-app>.up.railway.app/api`
/// Or set [railwayProductionUrl] below for zero-flag release builds.
enum LocalNetworkTarget {
  auto,
  androidEmulator,
  localhost,
  physicalDevice,
  railway,
}

class ApiConfig {
  /// Switch to [LocalNetworkTarget.railway] after deploying `server/` to Railway
  /// if you want builds without passing `--dart-define=API_BASE_URL=...`.
  static const LocalNetworkTarget environmentTarget = LocalNetworkTarget.auto;

  /// Replace with your deployed Railway URL (e.g. 'https://infraksyon-api.up.railway.app/api')
  static const String railwayProductionUrl =
      'https://infraksyon.up.railway.app/api';

  /// Replace with your PC's local Wi-Fi IPv4 address (e.g., 192.168.1.25)
  /// when testing on a physical phone over the same Wi-Fi network.
  static const String localLanIp = '192.168.1.100';

  static const String _envOverride = String.fromEnvironment('API_BASE_URL');

  static String _normalizeApiUrl(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.endsWith('/api')) return trimmed;
    return '$trimmed/api';
  }

  static String get baseUrl {
    if (_envOverride.trim().isNotEmpty) {
      return _normalizeApiUrl(_envOverride);
    }
    if (railwayProductionUrl.trim().isNotEmpty) {
      return _normalizeApiUrl(railwayProductionUrl);
    }
    switch (environmentTarget) {
      case LocalNetworkTarget.railway:
        return _normalizeApiUrl(railwayProductionUrl);
      case LocalNetworkTarget.androidEmulator:
        return 'http://10.0.2.2:4000/api';
      case LocalNetworkTarget.localhost:
        return 'http://localhost:4000/api';
      case LocalNetworkTarget.physicalDevice:
        return 'http://$localLanIp:4000/api';
      case LocalNetworkTarget.auto:
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          return 'http://10.0.2.2:4000/api';
        }
        return 'http://localhost:4000/api';
    }
  }

  static String get serverOrigin {
    final uri = Uri.parse(baseUrl);
    final isDefaultPort =
        (uri.scheme == 'https' && uri.port == 443) ||
        (uri.scheme == 'http' && uri.port == 80) ||
        uri.port == 0;
    final portPart = uri.hasPort && !isDefaultPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }

  static String get socketUrl => serverOrigin;

  static String? resolveMediaUrl(String? pathOrUrl) {
    if (pathOrUrl == null || pathOrUrl.trim().isEmpty) return null;
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    if (pathOrUrl.startsWith('/')) {
      return '$serverOrigin$pathOrUrl';
    }
    return '$serverOrigin/$pathOrUrl';
  }
}
