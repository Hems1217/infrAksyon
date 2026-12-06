import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:web/web.dart' as web;
import 'app_theme.dart';
import 'in_app_camera_types.dart';

Future<InAppCameraCapture?> openInAppWebCamera({
  required BuildContext context,
  required CameraDevice preferredCamera,
  required String title,
}) {
  return showDialog<InAppCameraCapture>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _WebInAppCameraDialog(
      title: title,
      initialFrontCamera: preferredCamera == CameraDevice.front,
    ),
  );
}

class _WebInAppCameraDialog extends StatefulWidget {
  final String title;
  final bool initialFrontCamera;

  const _WebInAppCameraDialog({
    required this.title,
    required this.initialFrontCamera,
  });

  @override
  State<_WebInAppCameraDialog> createState() => _WebInAppCameraDialogState();
}

class _WebInAppCameraDialogState extends State<_WebInAppCameraDialog> {
  static int _viewCounter = 0;

  late bool _useFrontCamera;
  late final String _viewType;
  final web.HTMLVideoElement _video =
      web.document.createElement('video') as web.HTMLVideoElement;

  web.MediaStream? _stream;
  bool _initializing = true;
  String? _cameraError;
  Uint8List? _capturedBytes;

  @override
  void initState() {
    super.initState();
    _useFrontCamera = widget.initialFrontCamera;
    _viewCounter += 1;
    _viewType = 'infraksyon-webcam-$_viewCounter';

    _video.autoplay = true;
    _video.muted = true;
    _video.playsInline = true;
    _video.style.width = '100%';
    _video.style.height = '100%';
    _video.style.objectFit = 'cover';
    _applyMirrorTransform();

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _video,
    );

    _startCameraStream();
  }

  void _applyMirrorTransform() {
    _video.style.transform = _useFrontCamera ? 'scaleX(-1)' : 'none';
  }

  @override
  void dispose() {
    _stopCameraStream();
    super.dispose();
  }

  void _stopCameraStream() {
    final active = _stream;
    if (active != null) {
      for (final track in active.getTracks().toDart) {
        track.stop();
      }
      _stream = null;
    }
    _video.srcObject = null;
  }

  Future<void> _startCameraStream() async {
    _stopCameraStream();
    if (mounted) {
      setState(() {
        _initializing = true;
        _cameraError = null;
        _capturedBytes = null;
      });
    }

    try {
      final constraints = web.MediaStreamConstraints(
        video: <String, Object>{
          'facingMode': _useFrontCamera ? 'user' : 'environment',
          'width': <String, Object>{'ideal': 1280},
          'height': <String, Object>{'ideal': 720},
        }.jsify()!,
        audio: false.toJS,
      );

      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(constraints)
          .toDart;

      if (!mounted) {
        for (final track in stream.getTracks().toDart) {
          track.stop();
        }
        return;
      }

      _stream = stream;
      _applyMirrorTransform();
      _video.srcObject = stream;
      await _video.play().toDart;

      if (!mounted) return;
      setState(() => _initializing = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError =
            'Camera unavailable or permission denied. Allow camera access or upload a photo from your device.';
      });
    }
  }

  void _captureFrame() {
    final width = _video.videoWidth > 0 ? _video.videoWidth : 1280;
    final height = _video.videoHeight > 0 ? _video.videoHeight : 720;

    final canvas =
        web.document.createElement('canvas') as web.HTMLCanvasElement;
    canvas.width = width;
    canvas.height = height;

    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    if (_useFrontCamera) {
      ctx.translate(width.toDouble(), 0);
      ctx.scale(-1, 1);
    }
    ctx.drawImage(_video, 0, 0, width.toDouble(), height.toDouble());

    final dataUrl = canvas.toDataURL('image/jpeg', 0.88.toJS);
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx < 0) return;

    final bytes = base64Decode(dataUrl.substring(commaIdx + 1));
    _stopCameraStream();
    setState(() => _capturedBytes = bytes);
  }

  void _confirmCapturedPhoto() {
    final bytes = _capturedBytes;
    if (bytes == null) return;
    final fileName =
        '${_useFrontCamera ? 'selfie' : 'id_capture'}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final file = XFile.fromData(
      bytes,
      mimeType: 'image/jpeg',
      name: fileName,
    );
    Navigator.of(context).pop(
      InAppCameraCapture(file: file, bytes: bytes, usedGalleryFallback: false),
    );
  }

  Future<void> _pickFromDeviceFallback() async {
    _stopCameraStream();
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 84,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    Navigator.of(context).pop(
      InAppCameraCapture(file: picked, bytes: bytes, usedGalleryFallback: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.navyDark,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.photo_camera_rounded,
                    color: AppColors.primaryOrange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.pureWhite,
                      ),
                    ),
                  ),
                  if (_capturedBytes == null)
                    IconButton(
                      tooltip: 'Switch Front / Rear Camera',
                      onPressed: () {
                        _useFrontCamera = !_useFrontCamera;
                        _startCameraStream();
                      },
                      icon: const Icon(
                        Icons.cameraswitch_rounded,
                        color: Colors.white70,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    color: Colors.black,
                    child: _capturedBytes != null
                        ? Image.memory(_capturedBytes!, fit: BoxFit.cover)
                        : _cameraError != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.videocam_off_rounded,
                                        color: Colors.white60,
                                        size: 40,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _cameraError!,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.inter(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  HtmlElementView(viewType: _viewType),
                                  if (_initializing)
                                    const Center(
                                      child: CircularProgressIndicator(
                                        color: AppColors.primaryOrange,
                                      ),
                                    ),
                                  if (!_initializing)
                                    IgnorePointer(
                                      child: Center(
                                        child: Container(
                                          width: _useFrontCamera ? 190 : 280,
                                          height: _useFrontCamera ? 220 : 175,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              _useFrontCamera ? 110 : 14,
                                            ),
                                            border: Border.all(
                                              color: AppColors.primaryOrange
                                                  .withValues(alpha: 0.85),
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _capturedBytes != null
                    ? 'Make sure the photo is clear and readable before continuing.'
                    : (_useFrontCamera
                        ? 'Center your face clearly inside the frame.'
                        : 'Hold your Government ID steady inside the frame.'),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 14),
              if (_capturedBytes != null)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _startCameraStream,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white30),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Retake'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _confirmCapturedPhoto,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryOrange,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Use Photo'),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickFromDeviceFallback,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white30),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                      ),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Gallery'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            (_initializing || _cameraError != null)
                                ? null
                                : _captureFrame,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryOrange,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('Capture Photo'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
