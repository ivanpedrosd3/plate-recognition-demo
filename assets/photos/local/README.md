# Private local photograph fixtures

Optional user-provided photographs (not distributed with this repository).
The opt-in build expects `vw.jpg` (678 × 452) and `fiat.jpg` (639 × 478) at this path, matching the annotated regions in `lib/domain/photo_fixtures.dart`. These are specific fixtures, not arbitrary uploads. JPEG files are ignored by Git. Do not publish the private build or these images without confirming permission.

`flutter build web --release --base-href /plate-recognition-demo/ --no-web-resources-cdn --dart-define=INCLUDE_LOCAL_PHOTOS=true`
