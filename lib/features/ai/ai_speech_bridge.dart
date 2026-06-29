import 'ai_voice_speech_stub.dart'
    if (dart.library.html) 'ai_voice_speech_web.dart';

void speakText(String text, String lang) => speakTextImpl(text, lang);
void stopSpeech() => stopSpeechImpl();
String createBlobUrl(List<int> bytes, String mimeType) => createBlobUrlImpl(bytes, mimeType);
Future<void> downloadAudioBytesOnWeb(List<int> bytes, String mimeType) => downloadAudioBytesOnWebImpl(bytes, mimeType);
