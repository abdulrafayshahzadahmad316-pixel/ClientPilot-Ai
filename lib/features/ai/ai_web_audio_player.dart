import 'ai_web_audio_player_stub.dart'
    if (dart.library.html) 'ai_web_audio_player_web.dart';

export 'ai_web_audio_player_stub.dart'
    if (dart.library.html) 'ai_web_audio_player_web.dart';

WebAudioPlayer createWebAudioPlayer() => WebAudioPlayer();
