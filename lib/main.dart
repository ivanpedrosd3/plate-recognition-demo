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

class LabScreen extends StatefulWidget {
  const LabScreen({super.key});
  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  ScanResult? result;
  PhotoFixture photo = photoFixtures.first;
  String? scanError;
  final history = <({String name, ScanResult result})>[];
  bool busy = false;
  int epoch = 0;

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
    final selectedPhoto = photo;
    setState(() {
      busy = true;
      scanError = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted || currentEpoch != epoch) return;
    try {
      final output = const PhotoRecognizer().scan(
        await loadPhotoRaster(selectedPhoto),
        selectedPhoto,
      );
      if (!mounted || currentEpoch != epoch) return;
      setState(() {
        result = output;
        busy = false;
        history.insert(0, (name: selectedPhoto.name, result: output));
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
                    'Select a real vehicle photograph and read its plate characters from image pixels on your device.',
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
                            'Photographs use annotated crop regions. Public examples have fictional replacement plates. Optional local photos retain their visible plates. No camera, network API or trained YOLO model.',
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
        const _Heading('Vehicle photograph', 'Choose a vehicle to scan.'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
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
              'Real vehicle photograph. ${result?.box != null ? 'Plate and character bounds highlighted.' : 'No detection overlay yet.'}',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: photo.width / photo.height,
              child: CustomPaint(
                foregroundPainter: _PhotoOverlay(photo, result),
                child: Image.asset(
                  photo.asset,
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
              '${photo.width} × ${photo.height} pixels',
              style: const TextStyle(color: Color(0xff455b55), fontSize: 12),
            ),
            Text(
              photo.credit,
              style: const TextStyle(color: Color(0xff455b55), fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          photo.id.startsWith('local/')
              ? 'Original photograph · assisted crop and perspective correction.'
              : 'Photo · replaced plate · assisted crop and perspective correction.',
          style: const TextStyle(fontSize: 12, color: Color(0xff455b55)),
        ),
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
            'Annotated crop → rectification → OCR',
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
            title: 'Annotated plate region',
            detail: r == null
                ? 'Waiting'
                : r.box == null
                ? 'No candidate'
                : '${r.box!.width} × ${r.box!.height} pixel region',
          ),
          const Divider(),
          _Stage(
            icon: Icons.view_column_outlined,
            title: 'Character segmentation',
            detail: r == null
                ? 'Waiting'
                : '${r.characters.length} character regions',
          ),
          const Divider(),
          _Stage(
            icon: Icons.text_fields,
            title: 'Template OCR',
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
