// ignore: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

class WebAudioPlayer {
  html.AudioElement? _audio;
  Timer? _positionTimer;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  void Function()? onPlay;
  void Function()? onPause;
  void Function()? onComplete;
  void Function(Duration position)? onPositionChanged;
  void Function(Duration duration)? onDurationChanged;

  Future<void> loadBytes(Uint8List bytes, String mimeType) async {
    await stop();
    _audio = html.AudioElement();

    final blob = html.Blob([bytes], mimeType);
    final blobUrl = html.Url.createObjectUrlFromBlob(blob);
    _audio!.src = blobUrl;

    _audio!.onPlay.listen((_) {
      _isPlaying = true;
      onPlay?.call();
      _startPositionTracking();
    });

    _audio!.onPause.listen((_) {
      _isPlaying = false;
      onPause?.call();
      _stopPositionTracking();
    });

    _audio!.onEnded.listen((_) {
      _isPlaying = false;
      _position = Duration.zero;
      _stopPositionTracking();
      onComplete?.call();
    });

    _audio!.onDurationChange.listen((_) {
      final dur = _audio!.duration;
      if (dur.isFinite && !dur.isNaN) {
        _duration = Duration(milliseconds: (dur * 1000).round());
        onDurationChanged?.call(_duration);
      }
    });

    await _audio!.onCanPlay.first;
  }

  void _startPositionTracking() {
    _stopPositionTracking();
    _positionTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_audio != null && _isPlaying) {
        final pos = _audio!.currentTime;
        if (pos.isFinite && !pos.isNaN) {
          _position = Duration(milliseconds: (pos * 1000).round());
          onPositionChanged?.call(_position);
        }
      }
    });
  }

  void _stopPositionTracking() {
    _positionTimer?.cancel();
    _positionTimer = null;
  }

  Future<void> play() async {
    try {
      await _audio?.play();
    } catch (_) {}
  }

  Future<void> pause() async {
    try {
      _audio?.pause();
    } catch (_) {}
  }

  Future<void> seek(Duration position) async {
    if (_audio != null) {
      _audio!.currentTime = position.inMilliseconds / 1000.0;
      _position = position;
      onPositionChanged?.call(_position);
    }
  }

  Future<void> stop() async {
    _stopPositionTracking();
    _audio?.pause();
    _audio?.currentTime = 0;
    _isPlaying = false;
    _position = Duration.zero;
  }

  Duration get position => _position;
  Duration get duration => _duration;
  bool get playing => _isPlaying;

  void dispose() {
    _stopPositionTracking();
    _audio?.pause();
    _audio = null;
  }
}
