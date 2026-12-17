import 'dart:typed_data';
import 'dart:convert';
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

  Future<UploadedReading?> recognize(ui.Rect? crop) async {
    final json = await platform.recognizePhoto(
      bytes,
      crop?.left ?? -1,
      crop?.top ?? -1,
      crop?.right ?? -1,
      crop?.bottom ?? -1,
    );
    if (json == null) return null;
    final decoded = jsonDecode(json);
    if (decoded == null ||
        decoded is! Map<String, dynamic> ||
        decoded['text'] is! String) {
      return null;
    }
    final values = decoded['bounds'];
    ui.Rect? region;
    if (values is List &&
        values.length == 4 &&
        values.every((v) => v is num && v.isFinite && v >= 0 && v <= 1)) {
      final coords = values.cast<num>().map((v) => v.toDouble()).toList();
      if (coords[2] > coords[0] && coords[3] > coords[1]) {
        region = ui.Rect.fromLTRB(coords[0], coords[1], coords[2], coords[3]);
      }
    }
    return UploadedReading(decoded['text'] as String, region);
  }
}

final class UploadedReading {
  const UploadedReading(this.text, this.region);
  final String text;
  final ui.Rect? region;
}
