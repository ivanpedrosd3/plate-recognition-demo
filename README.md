# Plate recognition lab

An original Flutter/Dart computer vision demonstration by Ivan Pedro. Recognize plate characters from **real vehicle photographs**, entirely on the device. Bundled photos use annotated plate regions; web uploads use local Tesseract.js OCR. Public photographs have fictional replacement plates.

**[Open the web demo](https://ivanpedrosd3.github.io/plate-recognition-demo/)** · [Architecture](docs/ARCHITECTURE.md) · [Verification](docs/VERIFICATION.md)

## What it demonstrates

- A photo-only interface; generated scenes remain exclusively as internal algorithm regression fixtures.
- Dark-character segmentation, normalized bitmap template matching and rejection of uncertain results.
- Photographs with legacy gray and Mercosur-style fictional plates, annotated regions and perspective rectification.
- Visual region overlays, recognizable/absent/uncertain states and a five-entry in-memory history.
- Responsive Flutter UI, English and Brazilian Portuguese (EN/PT) language selector, semantic labels, automated widget and domain tests.

The engine receives only grayscale pixel values. The fixture generator knows the synthetic label; the recognition engine does not. Template similarity is not a calibrated confidence probability.

**Scope:** This is a demonstration, not a validated automatic license plate recognition system or a tracking service. Uploads use Tesseract.js LSTM OCR, not YOLO. Public plate identifiers are artificial. Optional user-provided photos are local-only and must not be redistributed without permission. The web upload accepts JPEG, PNG and WebP (12 MB maximum), automatically starts OCR on selection, highlights the localized character region when available, and offers drag-to-crop when automatic reading fails. Images remain in browser memory; no external service receives them. No camera, vehicle lookup, geolocation or network API are enabled. Native Android builds retain the bundled photo demo; upload OCR currently requires the web runtime. Photographed fixtures use manually annotated plate bounds and rectification; they do not establish automatic detector performance. See [photo sources and licenses](assets/photos/README.md).

## Run locally

Use Flutter **3.44.7** / Dart **3.12.2** (stable). The app uses Flutter SDK runtime libraries. Browser OCR assets are generated from pinned npm packages; no API key or external server is required.

```sh
(cd ocr && npm ci --ignore-scripts && npm run prepare:assets)
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run -d chrome
```

Optional private local photographs (not distributed with this repository): add the two instructor/user-provided image files to `assets/photos/local/` as specified in [the local fixture guide](assets/photos/local/README.md). Build with `--dart-define=INCLUDE_LOCAL_PHOTOS=true`. Do not deploy that private build publicly.

For an Android emulator or connected Android device:

```sh
flutter devices
flutter run -d <device-id>
flutter build apk --debug
```

Debug builds are for demonstration only, not production release signing or Play Store distribution. Android SDK/JDK and Flutter's documented prerequisites are required.

Deploy the web build to the project Pages path:

```sh
(cd ocr && npm ci --ignore-scripts && npm run prepare:assets)
flutter build web --release --base-href /plate-recognition-demo/ --no-web-resources-cdn
```

## Verification

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
python3 scripts/audit_pub.py
```

See the [CI workflow](.github/workflows/ci.yml) for dependency advisory checks, Chromium verification and Android debug compilation. OSV coverage is limited to locked hosted Pub packages; SDK and Android build-system risks are separate.

## License

MIT for original source and original synthetic bitmap regression fixtures. Photographs are separately licensed; see their attribution files. Flutter-generated platform scaffolding and bundled runtime/font assets remain subject to their respective upstream licenses. See Flutter's licenses and generated NOTICES in the build.

## Browser OCR components

Tesseract.js and Tesseract core are Apache-2.0; language data is distributed via the pinned language-data package. Build-time generation copies upstream license notices into the served OCR runtime. Models execute in a same-origin Web Worker. Automatic region proposals are heuristic; valid-looking text can still be incorrect. Review readings manually.
