import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'app_theme.dart';
import 'in_app_camera_stub.dart'
    if (dart.library.js_interop) 'in_app_camera_web.dart';
import 'roxas_map_config.dart';

enum GpsLockStatus {
  locked,
  outsideRoxas,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class GpsLockResult {
  final GpsLockStatus status;
  final LatLng? coordinates;
  final LatLng? rawCoordinates;
  final double? accuracyMeters;
  final String message;

  const GpsLockResult({
    required this.status,
    required this.message,
    this.coordinates,
    this.rawCoordinates,
    this.accuracyMeters,
  });

  bool get isLocked => status == GpsLockStatus.locked && coordinates != null;
  bool get hasAnyCoordinates => coordinates != null;
}

class CapturedPhotoResult {
  final XFile file;
  final Uint8List bytes;
  final bool usedGalleryFallback;

  const CapturedPhotoResult({
    required this.file,
    required this.bytes,
    this.usedGalleryFallback = false,
  });
}

/// Shared camera capture and high-accuracy GPS service used across
/// Map reporting, My Report creation, and Resident KYC registration.
class MediaLocationHelper {
  MediaLocationHelper._();

  static final ImagePicker _picker = ImagePicker();

  static bool get _isDesktopCameraUnsupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Captures a high-accuracy GPS fix. If the first reading is coarse (> 20 m),
  /// refines briefly using the active location stream before falling back to
  /// last known position on timeout.
  static Future<GpsLockResult> captureAccurateLocation({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const GpsLockResult(
          status: GpsLockStatus.serviceDisabled,
          message: 'Device GPS / Location Service is turned off.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const GpsLockResult(
          status: GpsLockStatus.permissionDenied,
          message: 'Location permission is required for accurate GPS tagging.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const GpsLockResult(
          status: GpsLockStatus.permissionDeniedForever,
          message:
              'Location permission is permanently denied. Enable it in App Settings.',
        );
      }

      Position? bestPos;
      try {
        bestPos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.best,
            timeLimit: timeout,
          ),
        );

        // If initial fix is coarse (> 20m), try refining briefly for GNSS precision
        if (bestPos.accuracy > 20.0) {
          bestPos = await _refinePositionSample(bestPos);
        }
      } catch (_) {
        bestPos = await Geolocator.getLastKnownPosition();
      }

      if (bestPos == null) {
        return const GpsLockResult(
          status: GpsLockStatus.unavailable,
          message: 'Unable to obtain GPS signal. Move to open sky or pin manually.',
        );
      }

      final raw = LatLng(bestPos.latitude, bestPos.longitude);
      final acc = bestPos.accuracy;
      if (!RoxasMapConfig.isInsideRoxas(raw)) {
        final clamped = RoxasMapConfig.clampToRoxas(raw);
        return GpsLockResult(
          status: GpsLockStatus.outsideRoxas,
          coordinates: clamped,
          rawCoordinates: raw,
          accuracyMeters: acc,
          message:
              'Device GPS is outside Roxas (${raw.latitude.toStringAsFixed(4)}, ${raw.longitude.toStringAsFixed(4)}) — pinned within Roxas.',
        );
      }

      return GpsLockResult(
        status: GpsLockStatus.locked,
        coordinates: raw,
        rawCoordinates: raw,
        accuracyMeters: acc,
        message: 'GPS locked (±${acc.round()} m)',
      );
    } catch (e) {
      return GpsLockResult(
        status: GpsLockStatus.unavailable,
        message: 'Location lookup failed: $e',
      );
    }
  }

  static Future<Position> _refinePositionSample(Position initial) async {
    var best = initial;
    final completer = Completer<Position>();
    StreamSubscription<Position>? sub;
    Timer? timer;

    void finish() {
      timer?.cancel();
      sub?.cancel();
      if (!completer.isCompleted) completer.complete(best);
    }

    timer = Timer(const Duration(seconds: 3), finish);
    try {
      sub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
        ),
      ).listen(
        (pos) {
          if (pos.accuracy < best.accuracy) {
            best = pos;
          }
          if (best.accuracy <= 12.0) {
            finish();
          }
        },
        onError: (_) => finish(),
        cancelOnError: true,
      );
    } catch (_) {
      finish();
    }

    return completer.future;
  }

  /// Opens rear/front camera (using the live in-app camera on Web or native
  /// device camera on Android/iOS) and falls back safely to Gallery if needed.
  static Future<CapturedPhotoResult?> pickPhoto({
    required BuildContext context,
    ImageSource source = ImageSource.camera,
    CameraDevice preferredCamera = CameraDevice.rear,
    String cameraTitle = 'In-App Camera',
  }) async {
    if (kIsWeb && source == ImageSource.camera) {
      final webCapture = await openInAppWebCamera(
        context: context,
        preferredCamera: preferredCamera,
        title: cameraTitle,
      );
      if (webCapture == null) return null;
      return CapturedPhotoResult(
        file: webCapture.file,
        bytes: webCapture.bytes,
        usedGalleryFallback: webCapture.usedGalleryFallback,
      );
    }

    var effectiveSource = source;
    var usedFallback = false;

    if (source == ImageSource.camera && _isDesktopCameraUnsupported) {
      effectiveSource = ImageSource.gallery;
      usedFallback = true;
    }

    try {
      final picked = await _picker.pickImage(
        source: effectiveSource,
        preferredCameraDevice: preferredCamera,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      return CapturedPhotoResult(
        file: picked,
        bytes: bytes,
        usedGalleryFallback: usedFallback,
      );
    } on PlatformException catch (e) {
      if (source == ImageSource.camera &&
          (e.code.contains('camera') || e.code.contains('unavailable'))) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Camera unavailable or permission denied — opening Gallery picker.',
              ),
            ),
          );
        }
        final fallback = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 82,
          maxWidth: 1600,
        );
        if (fallback == null) return null;
        return CapturedPhotoResult(
          file: fallback,
          bytes: await fallback.readAsBytes(),
          usedGalleryFallback: true,
        );
      }
      rethrow;
    } on UnimplementedError {
      final fallback = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (fallback == null) return null;
      return CapturedPhotoResult(
        file: fallback,
        bytes: await fallback.readAsBytes(),
        usedGalleryFallback: true,
      );
    }
  }

  static Future<ImageSource?> choosePhotoSourceSheet(
    BuildContext context, {
    String title = 'Capture or Select Photo',
  }) {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_rounded,
                    color: AppColors.primaryOrange,
                  ),
                  title: const Text('Take Photo with Camera'),
                  subtitle: const Text('Use device camera for live evidence'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_rounded,
                    color: AppColors.navyDark,
                  ),
                  title: const Text('Choose from Gallery'),
                  subtitle: const Text('Select an existing photo from device'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Displays actionable SnackBar guidance when GPS cannot lock.
  static void showGpsStatusFeedback(
    BuildContext context,
    GpsLockResult result,
  ) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    if (result.status == GpsLockStatus.serviceDisabled) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(result.message),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: () => Geolocator.openLocationSettings(),
          ),
        ),
      );
      return;
    }

    if (result.status == GpsLockStatus.permissionDeniedForever) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(result.message),
          action: SnackBarAction(
            label: 'App Settings',
            onPressed: () => Geolocator.openAppSettings(),
          ),
        ),
      );
      return;
    }

    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }
}
