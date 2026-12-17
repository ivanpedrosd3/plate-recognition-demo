import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'domain/recognition.dart';
import 'domain/photo_recognition.dart';
import 'domain/photo_fixtures.dart';
import 'photo_loader.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep the browser accessibility tree available for keyboard and AT users.
  if (kIsWeb) WidgetsBinding.instance.ensureSemantics();
  runApp(const PlateLab());
}

const ink = Color(0xff172725);
const teal = Color(0xff155c50);
const canvasColor = Color(0xfff3f5f0);

class PlateLab extends StatelessWidget {
  const PlateLab({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Plate recognition lab',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: teal, surface: Colors.white),
      scaffoldBackgroundColor: canvasColor,
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    ),
    home: const LabScreen(),
  );
}

const sceneNames = {
  SceneKind.clear: 'Clear image',
  SceneKind.dim: 'Low light',
  SceneKind.noisy: 'Pixel noise',
  SceneKind.missing: 'No plate',
};

class LabScreen extends StatefulWidget {
  const LabScreen({super.key});
  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  SceneKind kind = SceneKind.clear;
  int generation = 0;
  late Raster scene = generateScene(kind);
  ScanResult? result;
  PhotoFixture? photo;
  String? scanError;
  final history = <({String name, ScanResult result})>[];
  bool busy = false;
  int epoch = 0;

  void load(SceneKind next, {bool regenerate = false}) {
    if (regenerate) generation++;
    epoch++;
    final labels = ['DEMO42', 'TEST07', 'LAB123', 'ZERO19', 'PIXEL8'];
    setState(() {
      photo = null;
      scanError = null;
      kind = next;
      scene = generateScene(
        kind,
        label: labels[generation % labels.length],
        seed: 7 + generation,
      );
      result = null;
      busy = false;
    });
  }

  void selectPhoto(PhotoFixture fixture) {
    epoch++;
    setState(() {
      photo = fixture;
      result = null;
      scanError = null;
      busy = false;
    });
  }

  Future<void> scan() async {
    if (busy) return;
    final currentEpoch = epoch;
    final input = scene;
    final selectedPhoto = photo;
    setState(() {
      busy = true;
      scanError = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted || currentEpoch != epoch) return;
    try {
      final output = selectedPhoto == null
          ? const PlateRecognizer().scan(input)
          : const PhotoRecognizer().scan(
              await loadPhotoRaster(selectedPhoto),
              selectedPhoto,
            );
      if (!mounted || currentEpoch != epoch) return;
      setState(() {
        result = output;
        busy = false;
        history.insert(0, (
          name: selectedPhoto?.name ?? sceneNames[kind]!,
          result: output,
        ));
        if (history.length > 5) history.removeLast();
      });
    } catch (_) {
      if (!mounted || currentEpoch != epoch) return;
      setState(() {
        busy = false;
        result = null;
        scanError = 'The image could not be processed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: teal,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.document_scanner_outlined,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Plate recognition lab',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            Text(
                              'Computer vision demo',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xff465c57),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text(
                    'Read the pixels.\nNot the metadata.',
                    style: text.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                      letterSpacing: -1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Explore synthetic scenes and real vehicle photographs with fictional test plates. Read characters from image pixels on your device.',
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      color: Color(0xff455b55),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xffe2ece5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: teal),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Real vehicle photographs use replaced, fictional test plates and annotated crop regions. Synthetic scenes use automatic region detection. No camera, real registration data, network API or trained YOLO model.',
                            style: TextStyle(height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, c) {
                      final input = _inputPanel();
                      final output = _outputPanel();
                      if (c.maxWidth < 790) {
                        return Column(
                          children: [input, const SizedBox(height: 16), output],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: input),
                          const SizedBox(width: 18),
                          Expanded(flex: 4, child: output),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  _historyPanel(),
                  const SizedBox(height: 22),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text(
                    'Independent portfolio demonstration by Ivan Pedro. No personal data collected. Results apply only to the controlled fixtures and template alphabets.',
                    style: TextStyle(
                      color: Color(0xff455b55),
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputPanel() => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading(
          'Input scene',
          'Choose a generated scene or a photographed vehicle.',
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in SceneKind.values)
              ChoiceChip(
                label: Text(sceneNames[item]!),
                selected: photo == null && kind == item,
                onSelected: (_) => load(item),
              ),
            for (final fixture in photoFixtures)
              ChoiceChip(
                label: Text(fixture.name),
                selected: photo == fixture,
                onSelected: (_) => selectPhoto(fixture),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          image: true,
          label:
              '${photo == null ? 'Synthetic grayscale vehicle scene.' : 'Real vehicle photograph with a fictional test plate.'} ${result?.box != null ? 'Plate and character bounds highlighted.' : 'No detection overlay yet.'}',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: photo == null
                  ? scene.width / scene.height
                  : photo!.width / photo!.height,
              child: photo == null
                  ? CustomPaint(painter: _ScenePainter(scene, result))
                  : CustomPaint(
                      foregroundPainter: _PhotoOverlay(photo!, result),
                      child: Image.asset(
                        photo!.asset,
                        fit: BoxFit.fill,
                        excludeFromSemantics: true,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              photo == null
                  ? '300 × 168 pixels'
                  : '${photo!.width} × ${photo!.height} pixels',
              style: const TextStyle(color: Color(0xff455b55), fontSize: 12),
            ),
            Text(
              photo == null ? 'Fixture ${generation + 1}' : photo!.credit,
              style: const TextStyle(color: Color(0xff455b55), fontSize: 12),
            ),
          ],
        ),
        if (photo != null) ...[
          const SizedBox(height: 8),
          const Text(
            'Photo · replaced plate · assisted crop and perspective correction.',
            style: TextStyle(fontSize: 12, color: Color(0xff455b55)),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : scan,
              icon: const Icon(Icons.center_focus_strong),
              label: Text(busy ? 'Scanning…' : 'Run recognition'),
            ),
            if (photo == null)
              OutlinedButton.icon(
                onPressed: () => load(kind, regenerate: true),
                icon: const Icon(Icons.refresh),
                label: const Text('New scene'),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _outputPanel() {
    final r = result;
    final status = switch (r?.status) {
      ScanStatus.recognized => 'Recognized',
      ScanStatus.noPlate => 'No plate detected',
      ScanStatus.uncertain => 'Uncertain — rejected',
      null => 'Ready to scan',
    };
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            'Recognition result',
            photo == null
                ? 'Detection → segmentation → OCR'
                : 'Annotated crop → rectification → OCR',
          ),
          const SizedBox(height: 18),
          Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xffeff4ef),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    busy ? 'Processing image…' : (scanError ?? status),
                    style: const TextStyle(
                      color: teal,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    r?.text ?? '—',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    r?.similarity != null
                        ? 'Template similarity: ${(r!.similarity! * 100).toStringAsFixed(1)}%'
                        : 'No similarity score available.',
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Similarity is not a probability or a real-world accuracy estimate.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xff455b55),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Stage(
            icon: Icons.crop_free,
            title: photo == null
                ? '01   Plate detection'
                : '01   Annotated plate region',
            detail: r == null
                ? 'Waiting'
                : r.box == null
                ? 'No candidate'
                : '${r.box!.width} × ${r.box!.height} pixel region',
          ),
          const Divider(),
          _Stage(
            icon: Icons.view_column_outlined,
            title: '02   Character segmentation',
            detail: r == null
                ? 'Waiting'
                : '${r.characters.length} character regions',
          ),
          const Divider(),
          _Stage(
            icon: Icons.text_fields,
            title: '03   Template OCR',
            detail: r == null
                ? 'Waiting'
                : r.text == null
                ? 'No accepted reading'
                : '${r.characters.length} symbols accepted',
          ),
        ],
      ),
    );
  }

  Widget _historyPanel() => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: _Heading(
                'Recent scans',
                'Last five results in this session.',
              ),
            ),
            TextButton(
              onPressed: history.isEmpty ? null : () => setState(history.clear),
              child: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (history.isEmpty)
          const Text(
            'Run a scan to see results here.',
            style: TextStyle(color: Color(0xff455b55)),
          )
        else
          for (final entry in history) ...[
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                entry.result.status == ScanStatus.recognized
                    ? Icons.check_circle_outline
                    : Icons.info_outline,
                color: teal,
              ),
              title: Text(
                entry.result.text ??
                    (entry.result.status == ScanStatus.noPlate
                        ? 'No plate detected'
                        : 'Uncertain — rejected'),
              ),
              subtitle: Text(entry.name),
            ),
          ],
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xffdce4df)),
    ),
    child: child,
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      Text(
        subtitle,
        style: const TextStyle(color: Color(0xff455b55), fontSize: 13),
      ),
    ],
  );
}

class _Stage extends StatelessWidget {
  const _Stage({required this.icon, required this.title, required this.detail});
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: teal),
    title: Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    subtitle: Text(detail),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.image, this.result);
  final Raster image;
  final ScanResult? result;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / image.width, size.height / image.height);
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < image.height; y++) {
      var x = 0;
      while (x < image.width) {
        final tone = image.at(x, y);
        var end = x + 1;
        while (end < image.width && image.at(end, y) == tone) {
          end++;
        }
        paint.color = Color.fromARGB(255, tone, tone, tone);
        canvas.drawRect(
          Rect.fromLTRB(x.toDouble(), y.toDouble(), end.toDouble(), y + 1.0),
          paint,
        );
        x = end;
      }
    }
    void outline(Box box, Color color, double width) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color;
      canvas.drawRect(
        Rect.fromLTRB(
          box.left.toDouble(),
          box.top.toDouble(),
          box.right.toDouble(),
          box.bottom.toDouble(),
        ),
        p,
      );
    }

    if (result?.box != null) outline(result!.box!, const Color(0xff45e7b3), 2);
    for (final box in result?.characters ?? <Box>[]) {
      outline(box, const Color(0xffffd16e), 1);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.result != result;
}

class _PhotoOverlay extends CustomPainter {
  _PhotoOverlay(this.fixture, this.result);
  final PhotoFixture fixture;
  final ScanResult? result;
  @override
  void paint(Canvas canvas, Size size) {
    if (result == null) return;
    canvas.save();
    canvas.scale(size.width / fixture.width, size.height / fixture.height);
    final platePaint = Paint()
      ..color = const Color(0xff45e7b3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final path = Path()
      ..moveTo(fixture.plate.points.first.x, fixture.plate.points.first.y);
    for (final point in fixture.plate.points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    path.close();
    canvas.drawPath(path, platePaint);
    final glyphPaint = Paint()
      ..color = const Color(0xffffd16e)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final box in result!.characters) {
      canvas.drawRect(
        Rect.fromLTRB(
          box.left.toDouble(),
          box.top.toDouble(),
          box.right.toDouble(),
          box.bottom.toDouble(),
        ),
        glyphPaint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoOverlay oldDelegate) =>
      oldDelegate.fixture != fixture || oldDelegate.result != result;
}
