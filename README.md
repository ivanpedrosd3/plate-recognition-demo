# Plate recognition lab

An original Flutter/Dart computer vision demonstration by Ivan Pedro. Detect a plate-like region and recognize characters from **synthetic grayscale scenes and real vehicle photographs with fictional replacement plates**, entirely on the device.

**[Open the web demo](https://ivanpedrosd3.github.io/plate-recognition-demo/)** · [Architecture](docs/ARCHITECTURE.md) · [Verification](docs/VERIFICATION.md)

## What it demonstrates

- Deterministic synthetic images with randomized plate positions, lighting and noise.
- Bright connected-component detection with aspect-ratio and fill constraints.
- Dark-character segmentation, normalized bitmap template matching and rejection of uncertain results.
- Photographs with legacy gray and Mercosur-style fictional plates, annotated regions and perspective rectification.
- Visual region overlays, recognizable/absent/uncertain states and a five-entry in-memory history.
- Responsive Flutter UI, semantic labels, automated widget and domain tests.

The engine receives only grayscale pixel values. The fixture generator knows the synthetic label; the recognition engine does not. Template similarity is not a calibrated confidence probability.

**Scope:** This is not YOLO, a trained neural network, a real-world license plate reader, or a vehicle tracking service. The synthetic scenes and plate identifiers are artificial, no camera or arbitrary image uploads are enabled, and no vehicle records, geolocation, API credentials or personal information are collected. Photographed fixtures use manually annotated plate bounds and rectification; they do not establish automatic detector performance. See [photo sources and licenses](assets/photos/README.md).

## Run locally

Use Flutter **3.44.7** / Dart **3.12.2** (stable). The app uses Flutter SDK runtime libraries, without additional runtime plugins.

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run -d chrome
```

For an Android emulator or connected Android device:

```sh
flutter devices
flutter run -d <device-id>
flutter build apk --debug
```

Debug builds are for demonstration only, not production release signing or Play Store distribution. Android SDK/JDK and Flutter's documented prerequisites are required.

Deploy the web build to the project Pages path:

```sh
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

MIT for the original source and bitmap fixtures. Flutter-generated platform scaffolding and bundled runtime/font assets remain subject to their respective upstream licenses. See Flutter's licenses and generated NOTICES in the build.
