import 'dart:math';
import 'photo_recognition.dart';

const licensedPhotoFixtures = <PhotoFixture>[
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
    name: 'Mercosul plate',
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

const localPhotoFixtures = <PhotoFixture>[
  PhotoFixture(
    id: 'local/vw',
    name: 'Volkswagen · Mercosul',
    width: 678,
    height: 452,
    plate: PhotoQuad([
      Point(477, 271),
      Point(634, 266),
      Point(638, 322),
      Point(480, 331),
    ]),
    band: PhotoQuad([
      Point(493, 289),
      Point(625, 283),
      Point(626, 320),
      Point(494, 327),
    ]),
    credit: 'User-provided photograph · local only',
  ),
  PhotoFixture(
    id: 'local/fiat',
    name: 'Fiat · Mercosul',
    width: 639,
    height: 478,
    plate: PhotoQuad([
      Point(253, 325),
      Point(402, 323),
      Point(403, 372),
      Point(254, 371),
    ]),
    band: PhotoQuad([
      Point(265, 339),
      Point(389, 338),
      Point(389, 369),
      Point(265, 370),
    ]),
    credit: 'User-provided photograph · local only',
  ),
];
const photoFixtures = <PhotoFixture>[
  ...licensedPhotoFixtures,
  if (bool.fromEnvironment('INCLUDE_LOCAL_PHOTOS')) ...localPhotoFixtures,
];
