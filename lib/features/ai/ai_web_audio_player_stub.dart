import 'dart:typed_data';

class WebAudioPlayer {
  void Function()? onPlay;
  void Function()? onPause;
  void Function()? onComplete;
  void Function(Duration position)? onPositionChanged;
  void Function(Duration duration)? onDurationChanged;

  Future<void> loadBytes(Uint8List bytes, String mimeType) async {}
  Future<void> play() async {}
  Future<void> pause() async {}
  Future<void> seek(Duration position) async {}
  Future<void> stop() async {}
  Duration get position => Duration.zero;
  Duration get duration => Duration.zero;
  bool get playing => false;
  void dispose() {}
}
