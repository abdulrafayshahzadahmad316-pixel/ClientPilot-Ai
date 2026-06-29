// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:js' as js;

void speakTextImpl(String text, String lang) {
  final synth = js.context['speechSynthesis'];
  synth.callMethod('cancel', []);

  final jsCtor = js.context['SpeechSynthesisUtterance'];
  final utterance = js.JsObject(jsCtor as js.JsFunction, [text]);
  utterance['lang'] = lang;

  synth.callMethod('speak', [utterance]);
}

void stopSpeechImpl() {
  try {
    js.context['speechSynthesis'].callMethod('cancel', []);
  } catch (_) {}
}

String createBlobUrlImpl(List<int> bytes, String mimeType) {
  final blob = html.Blob([bytes], mimeType);
  return html.Url.createObjectUrlFromBlob(blob);
}

Future<void> downloadAudioBytesOnWebImpl(List<int> bytes, String mimeType) async {
  final ext = mimeType.contains('wav') ? 'wav' : 'mp3';
  final fileName = 'audopix_voice_${DateTime.now().millisecondsSinceEpoch}.$ext';
  final blob = html.Blob([bytes], mimeType);
  final blobUrl = html.Url.createObjectUrlFromBlob(blob);

  html.AnchorElement(href: blobUrl)
    ..setAttribute('download', fileName)
    ..click();

  html.Url.revokeObjectUrl(blobUrl);
}
