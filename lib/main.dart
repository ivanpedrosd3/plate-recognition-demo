import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'domain/recognition.dart';
import 'domain/photo_recognition.dart';
import 'domain/photo_fixtures.dart';
import 'photo_loader.dart';
import 'uploaded_ocr.dart';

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
  bool uploadError = false;
  bool picking = false;
  UploadedPhoto? uploaded;
  Rect? crop;
  Rect? detectedRegion;
  Offset? cropStart;
  bool cropping = false;
  final history = <({PhotoFixture? fixture, ScanResult result})>[];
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

  Future<void> uploadPhoto() async {
    if (busy || picking) return;
    setState(() {
      picking = true;
      uploadError = false;
    });
    try {
      final image = await UploadedPhoto.pick();
      if (!mounted || image == null) return;
      epoch++;
      setState(() {
        uploaded = image;
        detectedRegion = null;
        crop = null;
        cropping = false;
        result = null;
        scanError = false;
      });
      await scan();
    } catch (_) {
      if (mounted) setState(() => uploadError = true);
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  void selectPhoto(PhotoFixture fixture) {
    epoch++;
    setState(() {
      photo = fixture;
      uploaded = null;
      detectedRegion = null;
      crop = null;
      cropping = false;
      uploadError = false;
      result = null;
      scanError = false;
      busy = false;
    });
  }

  Future<void> scan() async {
    if (busy) return;
    final currentEpoch = epoch;
    final selectedPhoto = photo;
    final userPhoto = uploaded;
    final selectedCrop = crop;
    setState(() {
      busy = true;
      detectedRegion = null;
      scanError = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted || currentEpoch != epoch) return;
    try {
      final ScanResult output;
      Rect? localized;
      if (userPhoto != null) {
        final reading = await userPhoto
            .recognize(selectedCrop)
            .timeout(const Duration(seconds: 90));
        output = ScanResult(
          reading == null ? ScanStatus.uncertain : ScanStatus.recognized,
          text: reading?.text,
        );
        localized = reading?.region;
      } else {
        output = const PhotoRecognizer().scan(
          await loadPhotoRaster(selectedPhoto),
          selectedPhoto,
        );
      }
      if (!mounted || currentEpoch != epoch) return;
      setState(() {
        result = output;
        detectedRegion = localized;
        busy = false;
        history.insert(0, (
          fixture: userPhoto == null ? selectedPhoto : null,
          result: output,
        ));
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
                      'Independent portfolio demonstration by Ivan Pedro. No personal data collected. Uploaded photos use local OCR; results may contain errors.',
                      'Demonstração independente de portfólio por Ivan Pedro. Nenhum dado pessoal é coletado. Fotos enviadas usam OCR local; os resultados podem conter erros.',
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
                selected: uploaded == null && photo == fixture,
                onSelected: busy || picking
                    ? null
                    : (_) => selectPhoto(fixture),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (kIsWeb) ...[
          OutlinedButton.icon(
            onPressed: busy || picking ? null : uploadPhoto,
            icon: const Icon(Icons.upload_file),
            label: Text(tr('Upload a photo', 'Enviar uma foto')),
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              'JPG, PNG or WebP · up to 12 MB · automatic local OCR',
              'JPG, PNG ou WebP · até 12 MB · OCR local automático',
            ),
            style: const TextStyle(fontSize: 12, color: Color(0xff455b55)),
          ),
          if (uploadError)
            Text(
              tr(
                'Unable to open this image. Choose a supported image within the size limit.',
                'Não foi possível abrir a imagem. Escolha um formato compatível dentro do limite de tamanho.',
              ),
              style: const TextStyle(color: Colors.red),
            ),
        ],
        const SizedBox(height: 16),
        if (uploaded != null)
          _uploadedPreview()
        else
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
        if (uploaded == null) ...[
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
        ] else ...[
          const SizedBox(height: 8),
          Text('${uploaded!.width} × ${uploaded!.height} pixels'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        setState(() {
                          cropping = !cropping;
                          if (cropping) {
                            crop = null;
                            detectedRegion = null;
                            result = null;
                          }
                        });
                        if (!cropping) scan();
                      },
                icon: const Icon(Icons.crop),
                label: Text(
                  cropping
                      ? tr('Finish crop', 'Concluir recorte')
                      : tr('Select plate region', 'Selecionar região da placa'),
                ),
              ),
              if (crop != null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          setState(() {
                            crop = null;
                            detectedRegion = null;
                            cropping = false;
                            result = null;
                          });
                          scan();
                        },
                  child: Text(tr('Reset crop', 'Limpar recorte')),
                ),
            ],
          ),
          if (cropping)
            Text(
              tr(
                'Drag across the plate to select its region, then finish the crop.',
                'Arraste sobre a placa para selecionar sua região e conclua o recorte.',
              ),
            ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: busy || picking || cropping ? null : scan,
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

  Widget _uploadedPreview() {
    final image = uploaded!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: AspectRatio(
        aspectRatio: image.width / image.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            Offset normalized(Offset point) => Offset(
              (point.dx / constraints.maxWidth).clamp(0.0, 1.0),
              (point.dy / constraints.maxHeight).clamp(0.0, 1.0),
            );
            final selected = cropping ? crop : detectedRegion ?? crop;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: cropping
                  ? (details) => setState(() {
                      cropStart = normalized(details.localPosition);
                      crop = null;
                    })
                  : null,
              onPanUpdate: cropping
                  ? (details) => setState(() {
                      if (cropStart != null) {
                        crop = Rect.fromPoints(
                          cropStart!,
                          normalized(details.localPosition),
                        );
                      }
                    })
                  : null,
              onPanEnd: cropping
                  ? (_) => setState(() {
                      if (crop != null &&
                          (crop!.width < .015 || crop!.height < .015)) {
                        crop = null;
                      }
                      cropStart = null;
                    })
                  : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    image.bytes,
                    fit: BoxFit.fill,
                    semanticLabel: tr(
                      detectedRegion == null
                          ? 'Uploaded photograph'
                          : 'Uploaded photograph with localized plate characters',
                      detectedRegion == null
                          ? 'Fotografia enviada'
                          : 'Fotografia enviada com caracteres da placa localizados',
                    ),
                  ),
                  if (selected != null)
                    Positioned(
                      left: selected.left * constraints.maxWidth,
                      top: selected.top * constraints.maxHeight,
                      width: selected.width * constraints.maxWidth,
                      height: selected.height * constraints.maxHeight,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xff45e7b3),
                              width: 3,
                            ),
                            color: const Color(0x3345e7b3),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _outputPanel() {
    final r = result;
    final status = statusLabel(r?.status);
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            tr('Recognition result', 'Resultado do reconhecimento'),
            uploaded != null
                ? tr(
                    'Local neural OCR · Tesseract',
                    'OCR neural local · Tesseract',
                  )
                : tr(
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
                                  'The image could not be processed. Retry or select the plate region.',
                                  'Não foi possível processar a imagem. Tente novamente ou selecione o recorte da placa.',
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
                  if (uploaded == null) ...[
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
                ],
              ),
            ),
          ),
          if (uploaded != null) ...[
            const SizedBox(height: 14),
            Text(
              tr(
                'Automatic search or manual crop · Brazilian plate formats',
                'Busca automática ou recorte manual · formatos brasileiros de placa',
              ),
            ),
            if (r?.status == ScanStatus.uncertain)
              Text(
                tr(
                  'No unique valid plate was read. Select the plate region or use a sharper image.',
                  'Nenhuma placa válida única foi lida. Selecione a região da placa ou use uma imagem mais nítida.',
                ),
              ),
          ] else ...[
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
              subtitle: Text(
                entry.fixture == null
                    ? tr('Uploaded photograph', 'Fotografia enviada')
                    : photoName(entry.fixture!),
              ),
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
