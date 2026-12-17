import 'package:flutter_test/flutter_test.dart';
import 'package:plate_recognition_demo/domain/photo_fixtures.dart';
import 'package:plate_recognition_demo/domain/photo_recognition.dart';
import 'package:plate_recognition_demo/domain/recognition.dart';
import 'package:plate_recognition_demo/photo_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('OCR reads both photographed fixtures from JPEG pixels', () async {
    final expected = ['TST-1234', 'TST1A34'];
    for (var i = 0; i < photoFixtures.length; i++) {
      final f = photoFixtures[i],
          raster = await loadPhotoRaster(photoFixtures[i]);
      final result = const PhotoRecognizer().scan(raster, f);
      expect(
        result.status,
        ScanStatus.recognized,
        reason:
            '${f.name}: ${result.text}, ${result.characters.length}, ${result.similarity}',
      );
      expect(result.text, expected[i]);
      expect(result.characters.length, 7);
    }
  });
  test(
    'removing the photographed character pixels prevents recognition',
    () async {
      final f = photoFixtures.first,
          raster = await loadPhotoRaster(photoFixtures.first);
      raster.fill(f.plate.bounds(), 220);
      expect(
        const PhotoRecognizer().scan(raster, f).status,
        ScanStatus.uncertain,
      );
    },
  );
}
