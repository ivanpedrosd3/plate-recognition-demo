import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

class PlateLab extends StatefulWidget {
  const PlateLab({super.key});
  @override
  State<PlateLab> createState() => _PlateLabState();
}

class _PlateLabState extends State<PlateLab> {
  Locale locale = const Locale('en');
  void changeLocale(Locale next) => setState(() => locale = next);
  @override
  Widget build(BuildContext context) => MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    onGenerateTitle: (_) => locale.languageCode == 'pt'
        ? 'Laboratório de reconhecimento de placas'
        : 'Plate recognition lab',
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
    home: LabScreen(locale: locale, onLocaleChanged: changeLocale),
  );
}

class LabScreen extends StatefulWidget {
  const LabScreen({
    super.key,
    required this.locale,
    required this.onLocaleChanged,
  });
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;
  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  ScanResult? result;
  PhotoFixture photo = photoFixtures.first;
  bool scanError = false;
  final history = <({PhotoFixture fixture, ScanResult result})>[];
  bool busy = false;
  int epoch = 0;

  bool get pt => widget.locale.languageCode == 'pt';
  String tr(String en, String portuguese) => pt ? portuguese : en;
  String photoName(PhotoFixture fixture) => switch (fixture.id) {
    'legacy' => tr('Legacy gray plate', 'Placa cinza antiga'),
    'mercosur' => tr('Mercosul plate', 'Placa Mercosul'),
    _ => fixture.name,
  };
  String photoCredit(PhotoFixture fixture) => fixture.id.startsWith('local/')
      ? tr(
          'User-provided photograph · local only',
          'Foto fornecida pelo usuário · apenas local',
        )
      : fixture.credit;

  String statusLabel(ScanStatus? status) => switch (status) {
    ScanStatus.recognized => tr('Recognized', 'Reconhecida'),
    ScanStatus.noPlate => tr('No plate detected', 'Nenhuma placa detectada'),
    ScanStatus.uncertain => tr('Uncertain — rejected', 'Incerta — rejeitada'),
    null => tr('Ready to scan', 'Pronto para reconhecer'),
  };

  Widget languageSwitch() => Semantics(
    label: tr('Language', 'Idioma'),
    child: SegmentedButton<Locale>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: Locale('en'),
          label: Text('EN'),
          tooltip: 'English',
        ),
        ButtonSegment(
          value: Locale('pt', 'BR'),
          label: Text('PT'),
          tooltip: 'Português (Brasil)',
        ),
      ],
      selected: {widget.locale},
      onSelectionChanged: (selected) => widget.onLocaleChanged(selected.first),
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        tapTargetSize: MaterialTapTargetSize.padded,
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? teal : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : teal,
        ),
      ),
    ),
  );

  void selectPhoto(PhotoFixture fixture) {
    epoch++;
    setState(() {
      photo = fixture;
      result = null;
      scanError = false;
      busy = false;
    });
  }

  Future<void> scan() async {
    if (busy) return;
    final currentEpoch = epoch;
    final selectedPhoto = photo;
    setState(() {
      busy = true;
      scanError = false;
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
        history.insert(0, (fixture: selectedPhoto, result: output));
        if (history.length > 5) history.removeLast();
      });
    } catch (_) {
      if (!mounted || currentEpoch != epoch) return;
      setState(() {
        busy = false;
        result = null;
        scanError = true;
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
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final brand = Row(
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
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(
                                    'Plate recognition lab',
                                    'Laboratório de placas',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                  ),
                                ),
                                Text(
                                  tr(
                                    'Computer vision demo',
                                    'Demonstração de visão computacional',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xff465c57),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                      final selector = languageSwitch();
                      if (constraints.maxWidth < 600) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            brand,
                            const SizedBox(height: 12),
                            selector,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: brand),
                          const SizedBox(width: 16),
                          selector,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text(
                    tr(
                      'Read the pixels.\nNot the metadata.',
                      'Leia os pixels.\nNão os metadados.',
                    ),
                    style: text.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                      letterSpacing: -1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'Select a real vehicle photograph and read its plate characters from image pixels on your device.',
                      'Selecione uma fotografia real de um veículo e reconheça os caracteres da placa a partir dos pixels da imagem, no seu dispositivo.',
                    ),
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
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: teal),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr(
                              'Photographs use annotated crop regions. Public examples have fictional replacement plates. Optional local photos retain their visible plates. No camera, network API or trained YOLO model.',
                              'As fotografias usam regiões de recorte anotadas. Os exemplos públicos têm placas fictícias substituídas. As fotos locais opcionais mantêm suas placas visíveis. Sem câmera, API de rede ou modelo YOLO treinado.',
                            ),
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
                  Text(
                    tr(
                      'Independent portfolio demonstration by Ivan Pedro. No personal data collected. Results apply only to the controlled fixtures and template alphabets.',
                      'Demonstração independente de portfólio por Ivan Pedro. Nenhum dado pessoal é coletado. Os resultados se limitam às imagens controladas e aos alfabetos de referência.',
                    ),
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
        _Heading(
          tr('Vehicle photograph', 'Fotografia do veículo'),
          tr(
            'Choose a vehicle to scan.',
            'Escolha um veículo para reconhecimento.',
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final fixture in photoFixtures)
              ChoiceChip(
                label: Text(photoName(fixture)),
                selected: photo == fixture,
                onSelected: (_) => selectPhoto(fixture),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          image: true,
          label:
              '${tr('Real vehicle photograph.', 'Fotografia real de veículo.')} ${result?.box != null ? tr('Plate and character bounds highlighted.', 'Regiões da placa e dos caracteres destacadas.') : tr('No detection overlay yet.', 'Nenhuma região destacada ainda.')} ',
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
              photoCredit(photo),
              style: const TextStyle(color: Color(0xff455b55), fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          photo.id.startsWith('local/')
              ? tr(
                  'Original photograph · assisted crop and perspective correction.',
                  'Fotografia original · recorte assistido e correção de perspectiva.',
                )
              : tr(
                  'Photo · replaced plate · assisted crop and perspective correction.',
                  'Foto · placa substituída · recorte assistido e correção de perspectiva.',
                ),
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
              label: Text(
                busy
                    ? tr('Scanning…', 'Reconhecendo…')
                    : tr('Run recognition', 'Executar reconhecimento'),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _outputPanel() {
    final r = result;
    final status = statusLabel(r?.status);
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            tr('Recognition result', 'Resultado do reconhecimento'),
            tr(
              'Annotated crop → rectification → OCR',
              'Recorte anotado → retificação → OCR',
            ),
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
                    busy
                        ? tr('Processing image…', 'Processando imagem…')
                        : (scanError
                              ? tr(
                                  'The image could not be processed.',
                                  'Não foi possível processar a imagem.',
                                )
                              : status),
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
                        ? '${tr('Template similarity', 'Similaridade dos modelos')}: ${(r!.similarity! * 100).toStringAsFixed(1).replaceAll('.', pt ? ',' : '.')}%'
                        : tr(
                            'No similarity score available.',
                            'Nenhum índice de similaridade disponível.',
                          ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    tr(
                      'Similarity is not a probability or a real-world accuracy estimate.',
                      'A similaridade não é uma probabilidade nem uma estimativa de precisão no mundo real.',
                    ),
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
            title: tr('Annotated plate region', 'Região anotada da placa'),
            detail: r == null
                ? tr('Waiting', 'Aguardando')
                : r.box == null
                ? tr('No candidate', 'Nenhuma região candidata')
                : '${r.box!.width} × ${r.box!.height} ${tr('pixel region', 'pixels na região')}',
          ),
          const Divider(),
          _Stage(
            icon: Icons.view_column_outlined,
            title: tr('Character segmentation', 'Segmentação de caracteres'),
            detail: r == null
                ? tr('Waiting', 'Aguardando')
                : '${r.characters.length} ${tr('character regions', 'regiões de caracteres')}',
          ),
          const Divider(),
          _Stage(
            icon: Icons.text_fields,
            title: tr('Template OCR', 'OCR por modelos de caracteres'),
            detail: r == null
                ? tr('Waiting', 'Aguardando')
                : r.text == null
                ? tr('No accepted reading', 'Nenhuma leitura aceita')
                : '${r.characters.length} ${tr('symbols accepted', 'símbolos aceitos')}',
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
            Expanded(
              child: _Heading(
                tr('Recent scans', 'Reconhecimentos recentes'),
                tr(
                  'Last five results in this session.',
                  'Últimos cinco resultados desta sessão.',
                ),
              ),
            ),
            TextButton(
              onPressed: history.isEmpty ? null : () => setState(history.clear),
              child: Text(tr('Clear', 'Limpar')),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (history.isEmpty)
          Text(
            tr(
              'Run a scan to see results here.',
              'Execute um reconhecimento para ver os resultados aqui.',
            ),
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
                entry.result.text ?? statusLabel(entry.result.status),
              ),
              subtitle: Text(photoName(entry.fixture)),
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
