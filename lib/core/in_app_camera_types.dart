import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

class InAppCameraCapture {
  final XFile file;
  final Uint8List bytes;
  final bool usedGalleryFallback;

  const InAppCameraCapture({
    required this.file,
    required this.bytes,
    this.usedGalleryFallback = false,
  });
}
