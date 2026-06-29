// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:async';
import 'package:flutter/foundation.dart';

Future<Uint8List> generateThumbnail(Uint8List bytes) async {
  final blob = html.Blob([bytes]);
  final url = html.Url.createObjectUrlFromBlob(blob);
  
  final completer = Completer<Uint8List>();
  final image = html.ImageElement(src: url);
  
  image.onLoad.listen((_) {
    final canvas = html.CanvasElement();
    const targetWidth = 400;
    final targetHeight = (image.height! * targetWidth / image.width!).round();
    
    canvas.width = targetWidth;
    canvas.height = targetHeight;
    
    final context = canvas.context2D;
    context.drawImageScaled(image, 0, 0, targetWidth, targetHeight);
    
    // Convert canvas to blob then to bytes
    canvas.toBlob('image/jpeg', 0.8).then((blob) {
      final reader = html.FileReader();
      reader.readAsArrayBuffer(blob);
      reader.onLoadEnd.listen((_) {
        completer.complete(Uint8List.fromList(reader.result as List<int>));
        html.Url.revokeObjectUrl(url);
      });
    });
  });
  
  image.onError.listen((e) {
    completer.complete(bytes); // Fallback to original on error
    html.Url.revokeObjectUrl(url);
  });
  
  return completer.future;
}
