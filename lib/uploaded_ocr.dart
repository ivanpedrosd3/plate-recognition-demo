import 'dart:typed_data';
import 'dart:ui' as ui;
import 'uploaded_ocr_stub.dart'
    if (dart.library.js_interop) 'uploaded_ocr_web.dart'
    as platform;

final class UploadedPhoto {
  const UploadedPhoto(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width, height;

  static Future<UploadedPhoto?> pick() async {
    final bytes = await platform.pickPhoto();
    if (bytes == null) return null;
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      try {
        return UploadedPhoto(bytes, frame.image.width, frame.image.height);
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  Future<String?> recognize(ui.Rect? crop) => platform.recognizePhoto(
    bytes,
    crop?.left ?? -1,
    crop?.top ?? -1,
    crop?.right ?? -1,
    crop?.bottom ?? -1,
  );
}
