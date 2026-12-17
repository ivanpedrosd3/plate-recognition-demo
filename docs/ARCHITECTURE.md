# Architecture

## Data flow

```mermaid
flowchart LR
  A[Synthetic fixture generator] -->|Uint8List pixels| B[Bright component detector]
  B -->|Candidate bounds| C[Column segmentation]
  C -->|Tight character bounds| D[Normalized template matcher]
  D --> E{Accepted?}
  E -->|Yes| F[Six symbols]
  E -->|No| G[Uncertain / no plate]
  F --> H[Flutter interface]
  G --> H
```

- `Raster`: bounded grayscale image; fixture labels are not part of its data contract.
- `generateScene`: deterministic 300 × 168 fixture rendering. Original 5 × 7 glyphs, six symbols, controlled lighting/noise. Examples are deliberately not standard vehicle registration identifiers.
- `PlateRecognizer`: four-connected bright-component search, geometry and density checks. Character column segmentation. Normalize tight bounds and compare to the original alphabet using binary pixel agreement. Reject individual low scores or insufficient margin between first and second matches. Bounding boxes use half-open pixel coordinates.
- `LabScreen`: explicit scene selection, scan action, overlays and session-only history. Epoch guard prevents stale results after a fixture change. No external data sources, persistent user storage, privileged permissions or runtime third-party SDKs.

Complexity: detector visits each pixel at most once; matcher has fixed template dimensions and alphabet size. Demo inputs are bounded to 1024 × 1024 pixels.

## Limitations and next steps

Axis-aligned, fixed alphabet, bright plate/dark character assumptions. No arbitrary fonts, camera capture, mobile hardware benchmark, confidence calibration, real data or YOLO detection. Synthetic test results cannot be extrapolated to photographic plates. A future separately scoped version could train and evaluate an original detector on licensed synthetic data with independent held-out fonts and transformations.

## Curated photo mode

Real, license-cleared vehicle photos with anonymized/replaced plates. A separate PhotoRecognizer rectifies a manually annotated character quadrilateral to a 340 × 69 raster, segments dark glyph columns, compares normalized pixels against Roboto Condensed templates, and rejects ambiguous matches or invalid Brazilian format. No expected plate string is supplied to the recognizer. Photo mode is assisted crop, not automatic localization.

## Web upload mode

The file chooser accepts JPEG, PNG and WebP up to 12 MB, rejects decoded images above 32 megapixels, and downsizes to 1800 pixels on the longest side. The browser converts the selected image to a local JPEG in memory. Flutter's conditional JS bridge calls a same-origin Tesseract.js worker with pinned LSTM language data. No image bytes are sent over the network. OCR first searches the entire image; when no complete Brazilian plate candidate is found, bounded connected-component grouping proposes up to eight character regions for local contrast adjustment and single-line OCR. Manual crop is an optional fallback. Ambiguous multiple candidates are rejected; format matching is not proof that the characters are correct. Native builds keep the curated photo path.

After file selection, the app immediately starts local OCR. The detailed bridge result includes the recognized text and optional normalized bounds derived from Tesseract OCR geometry or the actual character-region proposal. The display distinguishes automatic localization from manual selection; no fixture coordinates enter the uploaded-image path.
