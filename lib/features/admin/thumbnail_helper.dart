import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

Future<Uint8List> generateThumbnail(Uint8List bytes) async {
  return compute(_generateThumbnailSync, bytes);
}

Uint8List _generateThumbnailSync(Uint8List bytes) {
  final image = img.decodeImage(bytes);
  if (image == null) return bytes;
  final thumbnail = img.copyResize(image, width: 400);
  return Uint8List.fromList(img.encodeJpg(thumbnail, quality: 80));
}
