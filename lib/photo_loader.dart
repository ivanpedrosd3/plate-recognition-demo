import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'domain/recognition.dart';
import 'domain/photo_recognition.dart';

Future<Raster> loadPhotoRaster(PhotoFixture fixture) async {
  final data = await rootBundle.load(fixture.asset);
  final codec = await ui.instantiateImageCodec(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      final image = frame.image;
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) throw StateError('Photo pixels unavailable');
      final raster = Raster(image.width, image.height);
      for (var i = 0; i < raster.pixels.length; i++) {
        final j = i * 4;
        raster.pixels[i] =
            (bytes.getUint8(j) * 299 +
                bytes.getUint8(j + 1) * 587 +
                bytes.getUint8(j + 2) * 114) ~/
            1000;
      }
      return raster;
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
