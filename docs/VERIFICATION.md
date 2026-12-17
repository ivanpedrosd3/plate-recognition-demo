# Verification

## Local evidence — 2026-12-17

Flutter 3.44.7 / Dart 3.12.2. Static analysis passed. Ten tests passed, including 72 deterministic generated alphabet/position/noise fixtures, three scenario types, absent/blank plates, pixel erasure, invalid labels and oversized inputs. Widget tests cover scan/reject/history, 320 px reflow, labeled targets and Android touch target sizes, and 200% text scaling at 320 px. A header overflow discovered in the enlarged-text test was removed and the regression passed.

Web release compilation succeeded. CI publishes only when its web verification job succeeds; Android debug compilation is a separate job. No physical-device or manual screen-reader certification is asserted. See [Actions](https://github.com/ivanpedrosd3/plate-recognition-demo/actions) for remote evidence.

## Quality boundaries

The fixtures use the same original alphabet as the matching templates. This is a deterministic algorithm regression, not an independent machine learning benchmark. No labels are passed to the engine. No real vehicle images or private data are used. The Flutter accessibility checks assess labels and target dimensions, not complete WCAG conformance. All browser testing runs on isolated CI runners, not the shared personal Chrome.

## Photographic fixtures — 2026-12-17

Local static analysis, 12 tests and release web build passed. Two additional tests decode the actual bundled JPEGs, recognize TST-1234 and TST1A34 from their pixel data, and reject a fixture whose plate pixels were erased. Real vehicle photos are licensed, and the registrations are deliberately replaced. Annotated quadrilaterals assist localization; no arbitrary-image automatic detection, YOLO, real registration, or real-world recognition accuracy is asserted.

## Photo-only interface

The UI now exclusively presents photographed vehicles. Synthetic inputs are retained only as deterministic engine regressions. OCR considers the legacy or Mercosur letter/digit pattern and independent geometric block glyph variants. The minimum per-character template similarity is 0.70; scores are not calibrated probabilities. Two optional user-supplied photos pass private pixel-based tests and are excluded from Git and public Pages. These are curated examples, not a benchmark of general OCR accuracy.

## English and Brazilian Portuguese

The EN/PT selector changes the Flutter locale and the visible interface, including recognition status, history, captions, error messages and semantic labels. Widget regressions verify both directions, retention of recognition results and history, and Portuguese reflow at 320 px with 200% text scaling. The default locale is English; the selection is in memory for the current session.

## User-supplied images (web)
Browser OCR uses Tesseract.js 7.0.0, locally hosted model files, and Brazilian plate-format validation. Automatic search proposes character regions; manual selection can help on difficult photographs. OCR outputs are candidates, not identity verification. The runtime is not a production detector. Node tests validate parsing and region rejection; local Chromium execution is restricted by the host sandbox. Browser UI validation is pending in isolated CI.
