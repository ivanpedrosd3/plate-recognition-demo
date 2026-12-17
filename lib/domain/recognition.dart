import 'dart:math';
import 'dart:typed_data';

/// An intentionally narrow, grayscale image contract. No plate labels enter OCR.
final class Raster {
  Raster(this.width, this.height, [int background = 0])
    : assert(width > 0 && height > 0),
      pixels = Uint8List(width * height)
        ..fillRange(0, width * height, background);
  final int width, height;
  final Uint8List pixels;

  int at(int x, int y) => pixels[y * width + x];
  void set(int x, int y, int value) => pixels[y * width + x] = value;
  void fill(Box box, int value) {
    for (var y = max(0, box.top); y < min(height, box.bottom); y++) {
      for (var x = max(0, box.left); x < min(width, box.right); x++) {
        set(x, y, value);
      }
    }
  }
}

/// Half-open rectangle in source pixel coordinates.
final class Box {
  const Box(this.left, this.top, this.right, this.bottom);
  final int left, top, right, bottom;
  int get width => right - left;
  int get height => bottom - top;
  int get area => width * height;
}

/// Original 5 × 7 bitmap alphabet used for controlled synthetic experiments.
/// Each integer encodes one row, bit 4 at the left.
const glyphs = <String, List<int>>{
  'A': [14, 17, 17, 31, 17, 17, 17],
  'B': [30, 17, 17, 30, 17, 17, 30],
  'C': [14, 17, 16, 16, 16, 17, 14],
  'D': [30, 17, 17, 17, 17, 17, 30],
  'E': [31, 16, 16, 30, 16, 16, 31],
  'F': [31, 16, 16, 30, 16, 16, 16],
  'G': [14, 17, 16, 23, 17, 17, 14],
  'H': [17, 17, 17, 31, 17, 17, 17],
  'I': [31, 4, 4, 4, 4, 4, 31],
  'J': [7, 2, 2, 2, 18, 18, 12],
  'K': [17, 18, 20, 24, 20, 18, 17],
  'L': [16, 16, 16, 16, 16, 16, 31],
  'M': [17, 27, 21, 21, 17, 17, 17],
  'N': [17, 25, 21, 19, 17, 17, 17],
  'O': [14, 17, 17, 17, 17, 17, 14],
  'P': [30, 17, 17, 30, 16, 16, 16],
  'Q': [14, 17, 17, 17, 21, 18, 13],
  'R': [30, 17, 17, 30, 20, 18, 17],
  'S': [15, 16, 16, 14, 1, 1, 30],
  'T': [31, 4, 4, 4, 4, 4, 4],
  'U': [17, 17, 17, 17, 17, 17, 14],
  'V': [17, 17, 17, 17, 17, 10, 4],
  'W': [17, 17, 17, 21, 21, 27, 17],
  'X': [17, 17, 10, 4, 10, 17, 17],
  'Y': [17, 17, 10, 4, 4, 4, 4],
  'Z': [31, 1, 2, 4, 8, 16, 31],
  '0': [14, 17, 19, 21, 25, 17, 14],
  '1': [4, 12, 4, 4, 4, 4, 14],
  '2': [14, 17, 1, 2, 4, 8, 31],
  '3': [30, 1, 1, 14, 1, 1, 30],
  '4': [2, 6, 10, 18, 31, 2, 2],
  '5': [31, 16, 16, 30, 1, 1, 30],
  '6': [14, 16, 16, 30, 17, 17, 14],
  '7': [31, 1, 2, 4, 8, 8, 8],
  '8': [14, 17, 17, 14, 17, 17, 14],
  '9': [14, 17, 17, 15, 1, 1, 14],
};

enum SceneKind { clear, dim, noisy, missing }

/// Generates only synthetic fixtures. Labels stay in the fixture generator.
Raster generateScene(SceneKind kind, {String label = 'DEMO42', int seed = 7}) {
  if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(label)) {
    throw ArgumentError('Expected exactly six synthetic glyphs.');
  }
  final random = Random(seed);
  final image = Raster(300, 168, 44);
  image.fill(const Box(0, 0, 300, 75), 59);
  image.fill(const Box(0, 75, 300, 78), 92);
  image.fill(const Box(5, 139, 295, 142), 115);
  final x = 45 + random.nextInt(25), y = 22 + random.nextInt(12);
  image.fill(Box(x + 20, y, x + 170, y + 39), 108);
  image.fill(Box(x + 30, y + 5, x + 160, y + 36), 65);
  image.fill(Box(x, y + 34, x + 190, y + 102), 125);
  image.fill(Box(x + 5, y + 41, x + 185, y + 61), 97);
  image.fill(Box(x + 8, y + 73, x + 182, y + 94), 78);
  image.fill(Box(x + 18, y + 95, x + 48, y + 116), 23);
  image.fill(Box(x + 142, y + 95, x + 172, y + 116), 23);
  image.fill(Box(x + 8, y + 46, x + 40, y + 59), 158);
  image.fill(Box(x + 150, y + 46, x + 182, y + 59), 158);
  if (kind != SceneKind.missing) {
    final plateX = x + 35 + random.nextInt(8), plateY = y + 63;
    const scale = 3;
    final bright = kind == SceneKind.dim ? 178 : 231;
    final dark = kind == SceneKind.dim ? 48 : 22;
    image.fill(Box(plateX, plateY, plateX + 119, plateY + 35), bright);
    for (var i = 0; i < label.length; i++) {
      final bitmap = glyphs[label[i]]!;
      for (var row = 0; row < 7; row++) {
        for (var col = 0; col < 5; col++) {
          if ((bitmap[row] & (1 << (4 - col))) != 0) {
            final gx = plateX + 7 + i * 18 + col * scale,
                gy = plateY + 7 + row * scale;
            image.fill(Box(gx, gy, gx + scale, gy + scale), dark);
          }
        }
      }
    }
  }
  if (kind == SceneKind.noisy || kind == SceneKind.dim) {
    final amplitude = kind == SceneKind.noisy ? 22 : 5;
    for (var i = 0; i < image.pixels.length; i++) {
      image.pixels[i] =
          (image.pixels[i] + random.nextInt(2 * amplitude + 1) - amplitude)
              .clamp(0, 255);
    }
  }
  return image;
}

enum ScanStatus { recognized, noPlate, uncertain }

final class ScanResult {
  const ScanResult(
    this.status, {
    this.box,
    this.text,
    this.similarity,
    this.characters = const [],
  });
  final ScanStatus status;
  final Box? box;
  final String? text;

  /// Mean template similarity, not a calibrated probability.
  final double? similarity;
  final List<Box> characters;
}

/// Detect a bright connected region, segment dark glyphs, then compare normalized
/// glyph pixels against an alphabet. This receives only image pixels.
final class PlateRecognizer {
  const PlateRecognizer();

  ScanResult scan(Raster image) {
    if (image.width > 1024 || image.height > 1024) {
      throw ArgumentError('Image dimensions exceed demo limit.');
    }
    final candidate = _detect(image);
    if (candidate == null) return const ScanResult(ScanStatus.noPlate);
    final chars = _segment(image, candidate);
    if (chars.length != 6) {
      return ScanResult(
        ScanStatus.uncertain,
        box: candidate,
        characters: chars,
      );
    }
    final matches = chars.map((box) => _recognize(image, box)).toList();
    final mean = matches.fold(0.0, (sum, m) => sum + m.score) / matches.length;
    if (matches.any((m) => m.score < 0.88 || m.margin < 0.035)) {
      return ScanResult(
        ScanStatus.uncertain,
        box: candidate,
        similarity: mean,
        characters: chars,
      );
    }
    return ScanResult(
      ScanStatus.recognized,
      box: candidate,
      text: matches.map((m) => m.symbol).join(),
      similarity: mean,
      characters: chars,
    );
  }

  Box? _detect(Raster image) {
    final seen = Uint8List(image.pixels.length);
    Box? best;
    var bestArea = 0;
    // Bright plate background connects around the darker glyphs.
    for (var index = 0; index < seen.length; index++) {
      if (seen[index] != 0 || image.pixels[index] < 168) continue;
      final queue = <int>[index];
      seen[index] = 1;
      var left = image.width, right = 0, top = image.height, bottom = 0;
      for (var head = 0; head < queue.length; head++) {
        final i = queue[head], x = i % image.width, y = i ~/ image.width;
        left = min(left, x);
        right = max(right, x + 1);
        top = min(top, y);
        bottom = max(bottom, y + 1);
        void visit(int j) {
          if (seen[j] == 0 && image.pixels[j] >= 168) {
            seen[j] = 1;
            queue.add(j);
          }
        }

        if (x > 0) visit(i - 1);
        if (x + 1 < image.width) visit(i + 1);
        if (y > 0) visit(i - image.width);
        if (y + 1 < image.height) visit(i + image.width);
      }
      final box = Box(left, top, right, bottom);
      final ratio = box.width / box.height;
      if (box.width >= 65 &&
          box.height >= 20 &&
          ratio >= 2.8 &&
          ratio <= 4.2 &&
          queue.length / box.area >= 0.55 &&
          queue.length > bestArea) {
        best = box;
        bestArea = queue.length;
      }
    }
    return best;
  }

  List<Box> _segment(Raster image, Box box) {
    final found = <Box>[];
    int? start;
    var top = box.bottom, bottom = box.top;
    for (var x = box.left + 2; x <= box.right - 2; x++) {
      var minY = box.bottom, maxY = box.top;
      if (x < box.right - 2) {
        for (var y = box.top + 2; y < box.bottom - 2; y++) {
          if (image.at(x, y) < 100) {
            minY = min(minY, y);
            maxY = max(maxY, y + 1);
          }
        }
      }
      if (minY < maxY) {
        start ??= x;
        top = min(top, minY);
        bottom = max(bottom, maxY);
      } else if (start != null) {
        if (bottom - top >= 12 && x - start >= 3) {
          found.add(Box(start, top, x, bottom));
        }
        start = null;
        top = box.bottom;
        bottom = box.top;
      }
    }
    return found;
  }

  ({String symbol, double score, double margin}) _recognize(
    Raster image,
    Box box,
  ) {
    var best = '', first = -1.0, second = -1.0;
    for (final entry in glyphs.entries) {
      final bitmap = entry.value;
      // Normalize both candidate and template to the glyph's tight bounds.
      var left = 5, right = 0;
      for (final row in bitmap) {
        for (var x = 0; x < 5; x++) {
          if ((row & (1 << (4 - x))) != 0) {
            left = min(left, x);
            right = max(right, x + 1);
          }
        }
      }
      var correct = 0;
      const w = 20, h = 28;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final pixel =
              image.at(
                box.left + x * box.width ~/ w,
                box.top + y * box.height ~/ h,
              ) <
              100;
          final expected =
              (bitmap[y * 7 ~/ h] &
                  (1 << (4 - (left + x * (right - left) ~/ w)))) !=
              0;
          if (pixel == expected) correct++;
        }
      }
      final score = correct / (w * h);
      if (score > first) {
        second = first;
        first = score;
        best = entry.key;
      } else if (score > second) {
        second = score;
      }
    }
    return (symbol: best, score: first, margin: first - second);
  }
}
