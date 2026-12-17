import 'dart:math';
import 'photo_recognition.dart';

const photoFixtures = <PhotoFixture>[
  PhotoFixture(
    id: 'legacy',
    name: 'Legacy gray plate',
    width: 850,
    height: 566,
    plate: PhotoQuad([
      Point<double>(346.0, 275.0),
      Point<double>(522.0, 274.0),
      Point<double>(522.0, 332.0),
      Point<double>(346.0, 332.0),
    ]),
    band: PhotoQuad([
      Point<double>(348.472, 292.608),
      Point<double>(519.442, 291.937),
      Point<double>(519.442, 328.31),
      Point<double>(348.472, 328.372),
    ]),
    credit: 'Mariordo · CC BY-SA 3.0',
  ),
  PhotoFixture(
    id: 'mercosur',
    name: 'Mercosur plate',
    width: 1020,
    height: 950,
    plate: PhotoQuad([
      Point<double>(638.0, 438.0),
      Point<double>(792.0, 413.0),
      Point<double>(811.0, 496.0),
      Point<double>(659.0, 522.0),
    ]),
    band: PhotoQuad([
      Point<double>(646.766, 463.797),
      Point<double>(795.759, 439.206),
      Point<double>(807.663, 491.137),
      Point<double>(659.884, 516.334),
    ]),
    credit: 'Garagem do Jabulas · CC BY 3.0',
  ),
];
