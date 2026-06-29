import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gal/gal.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/app_theme.dart';
import '../../core/config.dart';
import '../../core/error_boundary.dart';
import '../credits/credits_provider.dart';
import '../credits/low_credits_modal.dart';
import 'ai_provider.dart';
import 'ai_speech_bridge.dart';
import 'ai_web_audio_player.dart';

class AIVoiceScreen extends ConsumerStatefulWidget {
  const AIVoiceScreen({super.key});

  @override
  ConsumerState<AIVoiceScreen> createState() => _AIVoiceScreenState();
}

class _AIVoiceScreenState extends ConsumerState<AIVoiceScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  int _charCount = 0;
  AudioPlayer? _audioPlayer;
  WebAudioPlayer? _webAudioPlayer;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  Timer? _positionTimer;

  final _voices = [
    {'id': 'en-US-Neural2-F', 'name': 'Athena', 'desc': 'Female · American English', 'lang': 'en-US', 'color': 0xFF9B6DFF},
    {'id': 'en-US-Neural2-J', 'name': 'Orion', 'desc': 'Male · American English', 'lang': 'en-US', 'color': 0xFF6C3EF4},
    {'id': 'en-GB-Neural2-A', 'name': 'Eleanor', 'desc': 'Female · British English', 'lang': 'en-GB', 'color': 0xFFF4A83E},
    {'id': 'en-GB-Neural2-B', 'name': 'Arthur', 'desc': 'Male · British English', 'lang': 'en-GB', 'color': 0xFFE67E22},
    {'id': 'en-IN-Standard-A', 'name': 'Priya', 'desc': 'Female · Indian English', 'lang': 'en-IN', 'color': 0xFF2ECC71},
    {'id': 'en-IN-Standard-B', 'name': 'Arjun', 'desc': 'Male · Indian English', 'lang': 'en-IN', 'color': 0xFF1ABC9C},
  ];

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _audioPlayer?.dispose();
    _webAudioPlayer?.dispose();
    _positionTimer?.cancel();
    super.dispose();
  }

  double _estimateDuration(String text) {
    final words = text.split(RegExp(r'\s+')).length;
    return (words / 2.5).clamp(1.0, 60.0);
  }

  Future<void> _playAudioBytes(Uint8List bytes, String mimeType) async {
    try {
      if (kIsWeb) {
        await _webAudioPlayer?.stop();
        final player = createWebAudioPlayer();
        _webAudioPlayer = player;

        player.onPositionChanged = (pos) { if (mounted) setState(() => _position = pos); };
        player.onDurationChanged = (dur) { if (mounted) setState(() => _duration = dur); };
        player.onPlay = () { if (mounted) setState(() => _isPlaying = true); };
        player.onPause = () { if (mounted) setState(() => _isPlaying = false); };
        player.onComplete = () { if (mounted) setState(() { _isPlaying = false; _position = Duration.zero; }); };

        await player.loadBytes(bytes, mimeType);
        await player.play();
      } else {
        await _audioPlayer?.stop();
        final player = AudioPlayer();
        _audioPlayer = player;

        final ext = mimeType.contains('wav') ? 'wav' : mimeType.contains('mpeg') ? 'mp3' : 'wav';
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/tts_output.$ext');
        await file.writeAsBytes(bytes);
        await player.setFilePath(file.path);

        player.positionStream.listen((pos) { if (mounted) setState(() => _position = pos); });
        player.durationStream.listen((dur) { if (mounted) setState(() => _duration = dur ?? Duration.zero); });
        player.playerStateStream.listen((state) {
          if (mounted) {
            setState(() => _isPlaying = state.playing);
            if (state.processingState == ProcessingState.completed) {
              setState(() { _isPlaying = false; _position = Duration.zero; });
            }
          }
        });
        await player.play();
      }
    } catch (e) {
      if (mounted) showErrorToast(context, 'Failed to play audio: $e');
    }
  }

  String _formatDuration(Duration d) {
    final min = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  Future<void> _speakOnWeb(String text) async {
    _positionTimer?.cancel();
    final estimatedMs = (_estimateDuration(text) * 1000).round();

    if (mounted) {
      setState(() {
        _isPlaying = true;
        _duration = Duration(milliseconds: estimatedMs);
        _position = Duration.zero;
      });
    }

    final startTime = DateTime.now();
    _positionTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (!mounted || !_isPlaying) { timer.cancel(); return; }
      final elapsed = DateTime.now().difference(startTime);
      if (elapsed < _duration) { setState(() => _position = elapsed); }
    });

    if (kIsWeb) {
      final voiceId = ref.read(aiVoiceProvider).selectedVoice;
      final voice = _voices.firstWhere((v) => v['id'] == voiceId);
      final lang = voice['lang'] as String;
      speakText(text, lang);
    }
  }

  void _stopWebSpeech() {
    _positionTimer?.cancel();
    stopSpeech();
    if (mounted) setState(() { _isPlaying = false; _position = Duration.zero; });
  }

  Future<void> _downloadVoice() async {
    try {
      final voiceState = ref.read(aiVoiceProvider);
      final bytes = voiceState.audioBytes;

      if (kIsWeb) {
        if (bytes != null) {
          await downloadAudioBytesOnWeb(bytes, voiceState.audioMimeType ?? 'audio/mpeg');
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Download started!'), backgroundColor: Colors.green),
          );
        } else {
          showErrorToast(context, 'Voice not available for download. Please regenerate.');
        }
      } else {
        if (bytes == null) { showErrorToast(context, 'No audio to download'); return; }
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/audopix_voice.mp3');
        await file.writeAsBytes(bytes);
        await Gal.putVideo(file.path, album: 'Audopix');
        try { await file.delete(); } catch (_) {}
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Voice saved to gallery!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) showErrorToast(context, 'Download failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final voiceState = ref.watch(aiVoiceProvider);
    final creditsAsync = ref.watch(creditsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppTheme.primaryPurple, AppTheme.accentGold]),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [BoxShadow(color: AppTheme.primaryPurple.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: const Icon(Icons.record_voice_over_rounded, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Text('AI Voice Studio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22, color: Colors.white.withValues(alpha: 0.95))),
          ],
        ),
        actions: [
          creditsAsync.when(
            data: (credits) => Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: credits.totalCredits >= AppConfig.aiGenerationCreditCost
                      ? [Colors.greenAccent.withValues(alpha: 0.2), Colors.greenAccent.withValues(alpha: 0.05)]
                      : [AppTheme.accentGold.withValues(alpha: 0.2), AppTheme.accentGold.withValues(alpha: 0.05)],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: credits.totalCredits >= AppConfig.aiGenerationCreditCost
                    ? Colors.greenAccent.withValues(alpha: 0.3) : AppTheme.accentGold.withValues(alpha: 0.3)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_awesome, size: 14, color: credits.totalCredits >= AppConfig.aiGenerationCreditCost ? Colors.greenAccent : AppTheme.accentGold),
                const SizedBox(width: 6),
                Text('${credits.totalCredits}', style: TextStyle(
                  color: credits.totalCredits >= AppConfig.aiGenerationCreditCost ? Colors.greenAccent : AppTheme.accentGold,
                  fontWeight: FontWeight.bold, fontSize: 13)),
              ]),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: MeshGradientBackground(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Text to Speech', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text('Convert your text into ultra-realistic, natural-sounding speech', style: TextStyle(color: Colors.grey[400], fontSize: 14, height: 1.4)),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: 0.06))),
                child: TextField(
                  controller: _textController,
                  maxLines: 7,
                  onChanged: (v) => setState(() => _charCount = v.length),
                  style: const TextStyle(color: Colors.white, height: 1.6, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Enter the text you want to convert to speech...',
                    hintStyle: TextStyle(color: Colors.grey[600]),
                    filled: true, fillColor: Colors.white.withValues(alpha: 0.03),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.all(20),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('$_charCount / 5000 characters', style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                  if (_charCount > 0) GestureDetector(
                    onTap: () { _textController.clear(); setState(() => _charCount = 0); },
                    child: Text('Clear', style: TextStyle(color: AppTheme.primaryPurple, fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              const SizedBox(height: 28),
              Row(children: [
                Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppTheme.accentGold.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.record_voice_over_rounded, color: AppTheme.accentGold, size: 18)),
                const SizedBox(width: 12),
                const Text('Select Voice Profile', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ]),
              const SizedBox(height: 16),
              SizedBox(height: 132, child: ListView.builder(
                scrollDirection: Axis.horizontal, itemCount: _voices.length,
                itemBuilder: (_, i) {
                  final voice = _voices[i];
                  final isSelected = voiceState.selectedVoice == voice['id'];
                  final accentColor = Color(voice['color'] as int);
                  return Padding(padding: const EdgeInsets.only(right: 12), child: GestureDetector(
                    onTap: () => ref.read(aiVoiceProvider.notifier).setVoice(voice['id'] as String),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250), curve: Curves.easeOutQuint, width: 140, padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isSelected ? accentColor.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isSelected ? accentColor : Colors.white.withValues(alpha: 0.06), width: isSelected ? 1.5 : 1),
                        boxShadow: isSelected ? [BoxShadow(color: accentColor.withValues(alpha: 0.2), blurRadius: 16, offset: const Offset(0, 4))] : [],
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: accentColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                            child: Icon(Icons.record_voice_over_rounded, size: 14, color: accentColor)),
                          if (isSelected) ...[const Spacer(), Container(width: 18, height: 18, decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle),
                            child: const Icon(Icons.check_rounded, size: 12, color: Colors.white))],
                        ]),
                        const SizedBox(height: 10),
                        Text(voice['name'] as String, style: TextStyle(color: isSelected ? Colors.white : Colors.grey[300], fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text(voice['desc'] as String, style: TextStyle(color: Colors.grey[500], fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                  ));
                },
              )),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(colors: [AppTheme.primaryPurple.withValues(alpha: 0.08), Colors.transparent], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.12)),
                ),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Generation Cost', style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                    const SizedBox(height: 4),
                    Row(children: [const Icon(Icons.auto_awesome, size: 14, color: AppTheme.accentGold), const SizedBox(width: 4),
                      Text('${AppConfig.aiGenerationCreditCost} credit', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))]),
                  ])),
                  Expanded(child: creditsAsync.when(
                    data: (c) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('Available', style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                      const SizedBox(height: 4),
                      Text('${c.totalCredits}', style: TextStyle(color: c.totalCredits >= AppConfig.aiGenerationCreditCost ? Colors.greenAccent : AppTheme.accentGold, fontWeight: FontWeight.bold, fontSize: 18)),
                    ]),
                    loading: () => const SizedBox.shrink(), error: (_, __) => const SizedBox.shrink(),
                  )),
                ]),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: voiceState.isLoading ? null : () async {
                  final text = _textController.text.trim();
                  if (text.isEmpty) { showErrorToast(context, 'Please enter some text to convert'); return; }
                  if (text.length < 3) { showErrorToast(context, 'Please enter at least 3 characters'); return; }
                  try {
                    await ref.read(aiVoiceProvider.notifier).generateVoice(text);
                    if (mounted) {
                      final newState = ref.read(aiVoiceProvider);
                      if (newState.audioUrl == 'web_speech') {
                        _speakOnWeb(text);
                      } else if (newState.audioBytes != null) {
                        await _playAudioBytes(newState.audioBytes!, newState.audioMimeType ?? 'audio/mpeg');
                      }
                      _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 500), curve: Curves.easeOutQuint);
                    }
                  } catch (e) {
                    final msg = e.toString().replaceAll('Exception: ', '');
                    if (msg.contains('INSUFFICIENT_CREDITS')) {
                      final credits = await ref.read(creditsProvider.future);
                      if (mounted) LowCreditsModal.show(context: context, requiredCredits: AppConfig.aiGenerationCreditCost, currentCredits: credits.totalCredits);
                    } else if (mounted) { showErrorToast(context, msg); }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryPurple, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), elevation: 8, shadowColor: AppTheme.primaryPurple.withValues(alpha: 0.4),
                ),
                child: voiceState.isLoading
                    ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)), SizedBox(width: 14), Text('Generating Voice...', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))])
                    : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.record_voice_over_rounded, size: 22), SizedBox(width: 10), Text('Generate Speech', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))]),
              ),
              if (voiceState.isLoading) ...[
                const SizedBox(height: 36),
                Container(padding: const EdgeInsets.all(32), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.2))),
                  child: const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    SizedBox(height: 40, width: 40, child: CircularProgressIndicator(strokeWidth: 3, color: AppTheme.primaryPurple)),
                    SizedBox(height: 20), Text('Synthesizing speech...', style: TextStyle(color: Colors.grey, fontSize: 14)),
                  ]))).animate().fade(duration: 500.ms),
              ],
              if (!voiceState.isLoading && (voiceState.audioBytes != null || voiceState.audioUrl == 'web_speech')) ...[
                const SizedBox(height: 36),
                const Text('Generated Audio', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(colors: [AppTheme.primaryPurple.withValues(alpha: 0.1), AppTheme.bgCard], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.25)),
                    boxShadow: [BoxShadow(color: AppTheme.primaryPurple.withValues(alpha: 0.1), blurRadius: 24, offset: const Offset(0, 8))],
                  ),
                  child: Column(children: [
                    Row(children: [
                      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
                        color: _isPlaying ? AppTheme.primaryPurple.withValues(alpha: 0.12) : Colors.greenAccent.withValues(alpha: 0.12), shape: BoxShape.circle),
                        child: Icon(_isPlaying ? Icons.volume_up_rounded : Icons.check_circle_rounded, size: 28, color: _isPlaying ? AppTheme.primaryPurple : Colors.greenAccent)),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_isPlaying ? 'Playing...' : 'Voice Generated', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 2),
                        Text(voiceState.text != null ? (voiceState.text!.length > 50 ? '${voiceState.text!.substring(0, 50)}...' : voiceState.text!) : '', style: TextStyle(color: Colors.grey[400], fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ])),
                    ]),
                    const SizedBox(height: 20),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(activeTrackColor: AppTheme.primaryPurple, inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                        thumbColor: AppTheme.primaryPurple, overlayColor: AppTheme.primaryPurple.withValues(alpha: 0.1), thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7), trackHeight: 4),
                      child: Slider(
                        value: _duration.inMilliseconds > 0 ? _position.inMilliseconds.toDouble().clamp(0.0, _duration.inMilliseconds.toDouble()) : 0.0,
                        max: _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0,
                        onChanged: voiceState.audioBytes != null
                            ? (v) async {
                                if (kIsWeb && _webAudioPlayer != null) { await _webAudioPlayer!.seek(Duration(milliseconds: v.toInt())); }
                                else { await _audioPlayer?.seek(Duration(milliseconds: v.toInt())); }
                              }
                            : null,
                      ),
                    ),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(_formatDuration(_position), style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                      Text(_formatDuration(_duration), style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                    ]),
                    const SizedBox(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      GestureDetector(
                        onTap: () {
                          if (voiceState.audioBytes != null && kIsWeb && _webAudioPlayer != null) {
                            _webAudioPlayer!.seek(Duration.zero);
                            _webAudioPlayer!.play();
                          } else if (voiceState.audioBytes != null) {
                            _audioPlayer?.seek(Duration.zero);
                          } else if (kIsWeb) {
                            _stopWebSpeech();
                            _speakOnWeb(voiceState.text ?? '');
                          }
                        },
                        child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), shape: BoxShape.circle),
                          child: Icon(Icons.replay_rounded, color: Colors.grey[400], size: 22)),
                      ),
                      const SizedBox(width: 20),
                      GestureDetector(
                        onTap: () async {
                          if (voiceState.audioBytes != null && kIsWeb && _webAudioPlayer != null) {
                            if (_isPlaying) { await _webAudioPlayer!.pause(); } else { await _webAudioPlayer!.play(); }
                          } else if (voiceState.audioBytes != null) {
                            if (_isPlaying) { await _audioPlayer?.pause(); } else { await _audioPlayer?.play(); }
                          } else if (kIsWeb) {
                            if (_isPlaying) { _stopWebSpeech(); } else { _speakOnWeb(voiceState.text ?? ''); }
                          }
                        },
                        child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [AppTheme.primaryPurple, AppTheme.primaryLight]), shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: AppTheme.primaryPurple.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 4))]),
                          child: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 32)),
                      ),
                      const SizedBox(width: 20),
                      GestureDetector(
                        onTap: _downloadVoice,
                        child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), shape: BoxShape.circle),
                          child: Icon(Icons.download_rounded, color: Colors.grey[400], size: 22)),
                      ),
                    ]),
                  ]),
                ).animate().fade(duration: 500.ms).scale(begin: const Offset(0.95, 0.95), curve: Curves.easeOutQuint),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
