import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_recognition_demo/domain/recognition.dart';

void main() {
  const engine = PlateRecognizer();
  test('clear, dim and noisy images are read from pixels', () {
    for (final kind in [SceneKind.clear, SceneKind.dim, SceneKind.noisy]) {
      final result = engine.scan(generateScene(kind, label: 'DEMO42'));
      expect(result.status, ScanStatus.recognized, reason: kind.name);
      expect(result.text, 'DEMO42');
      expect(result.characters.length, 6);
      expect(result.similarity, greaterThan(.95));
    }
  });
  test(
    'all alphabet glyphs, multiple scene positions and deterministic noise',
    () {
      final random = Random(112);
      final chars = glyphs.keys.toList();
      for (var i = 0; i < 72; i++) {
        final label = List.generate(
          6,
          (j) => i < 6 ? chars[i * 6 + j] : chars[random.nextInt(chars.length)],
        ).join();
        final kind = SceneKind.values[i % 3];
        final result = engine.scan(generateScene(kind, label: label, seed: i));
        expect(result.text, label, reason: '${kind.name}, fixture $i');
      }
    },
  );
  test('no plate and dark flat raster return no candidate', () {
    for (final image in [
      generateScene(SceneKind.missing),
      Raster(300, 168, 35),
    ]) {
      final result = engine.scan(image);
      expect(result.status, ScanStatus.noPlate);
      expect(result.text, isNull);
    }
  });
  test('blank bright rectangle is rejected, no invented reading', () {
    final image = Raster(300, 168, 30)..fill(const Box(80, 70, 199, 105), 231);
    final r = engine.scan(image);
    expect(r.status, ScanStatus.uncertain);
    expect(r.text, isNull);
  });
  test(
    'erasing the glyphs changes the result without changing fixture metadata',
    () {
      final image = generateScene(SceneKind.clear);
      final initial = engine.scan(image);
      expect(initial.status, ScanStatus.recognized);
      image.fill(initial.box!, 230);
      expect(engine.scan(image).status, ScanStatus.uncertain);
    },
  );
  test('invalid fixture labels and oversized images are rejected', () {
    expect(
      () => generateScene(SceneKind.clear, label: 'ABC'),
      throwsArgumentError,
    );
    expect(() => engine.scan(Raster(1025, 30)), throwsArgumentError);
  });
}
