import 'dart:math';

import 'recognition.dart';
import 'photo_templates.dart';

/// Quadrilateral annotated on a curated photograph, in original image coordinates.
/// This is assisted cropping, not automatic detection.
final class PhotoQuad {
  const PhotoQuad(this.points);
  final List<Point<double>> points;
  Point<double> map(double u, double v) {
    final p0 = points[0], p1 = points[1], p2 = points[2], p3 = points[3];
    final dx1 = p1.x - p2.x, dx2 = p3.x - p2.x, dx3 = p0.x - p1.x + p2.x - p3.x;
    final dy1 = p1.y - p2.y, dy2 = p3.y - p2.y, dy3 = p0.y - p1.y + p2.y - p3.y;
    final denominator = dx1 * dy2 - dx2 * dy1;
    final g = denominator.abs() < 1e-8
        ? 0.0
        : (dx3 * dy2 - dx2 * dy3) / denominator;
    final h = denominator.abs() < 1e-8
        ? 0.0
        : (dx1 * dy3 - dx3 * dy1) / denominator;
    final a = p1.x - p0.x + g * p1.x, b = p3.x - p0.x + h * p3.x;
    final d = p1.y - p0.y + g * p1.y, e = p3.y - p0.y + h * p3.y;
    final scale = g * u + h * v + 1;
    return Point(
      (a * u + b * v + p0.x) / scale,
      (d * u + e * v + p0.y) / scale,
    );
  }

  Box bounds() => Box(
    points.map((p) => p.x).reduce(min).floor(),
    points.map((p) => p.y).reduce(min).floor(),
    points.map((p) => p.x).reduce(max).ceil(),
    points.map((p) => p.y).reduce(max).ceil(),
  );
}

final class PhotoFixture {
  const PhotoFixture({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.plate,
    required this.band,
    required this.credit,
  });
  final String id, name, credit;
  final int width, height;
  final PhotoQuad plate, band;
  String get asset => 'assets/photos/$id.jpg';
}

/// Rectify the annotated character band, segment it, and compare actual image pixels.
/// No expected registration string is part of the recognizer's input.
final class PhotoRecognizer {
  const PhotoRecognizer();
  ScanResult scan(Raster source, PhotoFixture fixture) {
    if (source.width != fixture.width || source.height != fixture.height) {
      throw ArgumentError(
        'Photo dimensions do not match the annotated fixture.',
      );
    }
    final normalized = Raster(340, 69);
    for (var y = 0; y < normalized.height; y++) {
      for (var x = 0; x < normalized.width; x++) {
        final p = fixture.band.map(
          (x + .5) / normalized.width,
          (y + .5) / normalized.height,
        );
        final sx = p.x.round().clamp(0, source.width - 1),
            sy = p.y.round().clamp(0, source.height - 1);
        normalized.set(x, y, source.at(sx, sy));
      }
    }
    const threshold = 112;
    final glyphBounds = <Box>[];
    int? left;
    var top = normalized.height, bottom = 0;
    for (var x = 0; x <= normalized.width; x++) {
      var yMin = normalized.height, yMax = 0, count = 0;
      if (x < normalized.width) {
        for (var y = 2; y < normalized.height - 2; y++) {
          if (normalized.at(x, y) < threshold) {
            yMin = min(yMin, y);
            yMax = max(yMax, y + 1);
            count++;
          }
        }
      }
      if (count >= 4) {
        left ??= x;
        top = min(top, yMin);
        bottom = max(bottom, yMax);
      } else if (left != null) {
        if (bottom - top >= 30 && x - left >= 5) {
          glyphBounds.add(Box(left, top, x, bottom));
        }
        left = null;
        top = normalized.height;
        bottom = 0;
      }
    }
    Box mapped(Box b) => PhotoQuad([
      fixture.band.map(b.left / normalized.width, b.top / normalized.height),
      fixture.band.map(b.right / normalized.width, b.top / normalized.height),
      fixture.band.map(
        b.right / normalized.width,
        b.bottom / normalized.height,
      ),
      fixture.band.map(b.left / normalized.width, b.bottom / normalized.height),
    ]).bounds();
    final characters = glyphBounds.map(mapped).toList();
    if (glyphBounds.length != 7) {
      return ScanResult(
        ScanStatus.uncertain,
        box: fixture.plate.bounds(),
        characters: characters,
      );
    }
    final matches = <({String text, double similarity, double gap})>[];
    for (var index = 0; index < glyphBounds.length; index++) {
      final b = glyphBounds[index];
      final letter = index < 3 || (fixture.id != "legacy" && index == 4);
      final scores = <({String text, double similarity})>[];
      for (final template in photoTemplates.entries) {
        if (RegExp(r'^[A-Z]$').hasMatch(template.key) != letter) continue;
        var best = 0;
        for (final mask in [
          template.value,
          ...?blockGlyphVariants[template.key],
        ]) {
          var equal = 0;
          for (var y = 0; y < 28; y++) {
            for (var x = 0; x < 20; x++) {
              final pixel =
                  normalized.at(
                    b.left + ((x + .5) * b.width / 20).floor(),
                    b.top + ((y + .5) * b.height / 28).floor(),
                  ) <
                  threshold;
              if (pixel == (mask[y * 20 + x] == '1')) equal++;
            }
          }
          best = max(best, equal);
        }
        scores.add((text: template.key, similarity: best / 560));
      }
      scores.sort((a, b) => b.similarity.compareTo(a.similarity));

      matches.add((
        text: scores[0].text,
        similarity: scores[0].similarity,
        gap: scores[0].similarity - scores[1].similarity,
      ));
    }
    final similarity = matches.fold<double>(0, (a, b) => a + b.similarity) / 7;
    if (matches.any((m) => m.similarity < .70 || m.gap < .015)) {
      return ScanResult(
        ScanStatus.uncertain,
        box: fixture.plate.bounds(),
        characters: characters,
        similarity: similarity,
      );
    }
    final text = matches.map((m) => m.text).join();
    final valid = fixture.id == 'legacy'
        ? RegExp(r'^[A-Z]{3}[0-9]{4}$')
        : RegExp(r'^[A-Z]{3}[0-9][A-Z][0-9]{2}$');
    if (!valid.hasMatch(text)) {
      return ScanResult(
        ScanStatus.uncertain,
        box: fixture.plate.bounds(),
        characters: characters,
        similarity: similarity,
      );
    }
    return ScanResult(
      ScanStatus.recognized,
      box: fixture.plate.bounds(),
      characters: characters,
      similarity: similarity,
      text: fixture.id == 'legacy'
          ? '${text.substring(0, 3)}-${text.substring(3)}'
          : text,
    );
  }
}
