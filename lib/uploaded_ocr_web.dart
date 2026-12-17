import 'dart:js_interop';
import 'dart:typed_data';

@JS('pickPlatePhoto')
external JSPromise<JSUint8Array?> _pick();
@JS('recognizePlatePhotoDetailed')
external JSPromise<JSString?> _scan(
  JSUint8Array bytes,
  JSNumber left,
  JSNumber top,
  JSNumber right,
  JSNumber bottom,
);

Future<Uint8List?> pickPhoto() async => (await _pick().toDart)?.toDart;
Future<String?> recognizePhoto(
  Uint8List bytes,
  double left,
  double top,
  double right,
  double bottom,
) async => (await _scan(
  bytes.toJS,
  left.toJS,
  top.toJS,
  right.toJS,
  bottom.toJS,
).toDart)?.toDart;
