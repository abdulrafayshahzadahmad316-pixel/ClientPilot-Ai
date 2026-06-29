import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:dio/dio.dart' as dio;
import '../../core/config.dart';
import '../credits/credits_provider.dart';
import '../profile/api_keys_provider.dart';

enum AIMode { textToImage, imageToImage }

final aiModeProvider = StateProvider<AIMode>((ref) => AIMode.textToImage);

final aiImageGenerationProvider = StateNotifierProvider<AIImageNotifier, AIState>((ref) {
  return AIImageNotifier(ref);
});

class AIState {
  final bool isLoading;
  final String? generatedUrl;
  final String? error;
  final String? prompt;
  final AIMode mode;

  AIState({this.isLoading = false, this.generatedUrl, this.error, this.prompt, this.mode = AIMode.textToImage});

  AIState copyWith({bool? isLoading, String? generatedUrl, String? error, String? prompt, AIMode? mode}) {
    return AIState(
      isLoading: isLoading ?? this.isLoading,
      generatedUrl: generatedUrl,
      error: error,
      prompt: prompt ?? this.prompt,
      mode: mode ?? this.mode,
    );
  }
}

class ImageRatio {
  final String label;
  final String icon;
  final int width;
  final int height;
  final double ratio;

  const ImageRatio(this.label, this.icon, this.width, this.height, this.ratio);
}

const imageRatios = [
  ImageRatio('1:1', '◻', 1024, 1024, 1.0),
  ImageRatio('16:9', '▬', 1344, 768, 16 / 9),
  ImageRatio('9:16', '▮', 768, 1344, 9 / 16),
  ImageRatio('4:3', '▭', 1152, 896, 4 / 3),
  ImageRatio('3:4', '▯', 896, 1152, 3 / 4),
];

class AIImageNotifier extends StateNotifier<AIState> {
  AIImageNotifier(this.ref) : super(AIState());

  final Ref ref;

  static const _textToImageEndpoint = 'https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-schnell';
  static const _img2ImgEndpoints = [
    'https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-Kontext-dev',
    'https://api-inference.huggingface.co/models/stabilityai/stable-diffusion-xl-refiner-1.0',
  ];

  Future<void> generateImage(String prompt, {int width = 1024, int height = 1024, String? imageBase64, double strength = 0.7}) async {
    state = state.copyWith(isLoading: true, error: null, prompt: prompt);

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Please login to use AI features');

      final keys = await ref.read(userApiKeysProvider.future);
      if (!keys.hasHuggingFace) {
        throw Exception('NO_API_KEY');
      }

      final credits = await ref.read(creditsProvider.future);
      if (credits.totalCredits < AppConfig.aiGenerationCreditCost) {
        throw Exception('INSUFFICIENT_CREDITS');
      }

      final dioClient = dio.Dio();
      final token = keys.huggingfaceToken!;

      final imgData = imageBase64;
      if (imgData != null) {
        await _generateImg2Img(dioClient, token, prompt, imgData, width, height);
      } else {
        await _generateText2Img(dioClient, token, prompt, width, height);
      }
    } on dio.DioException catch (e) {
      final msg = e.response?.statusCode == 503
          ? 'Model is loading, please try again in 30 seconds'
          : 'API error: ${e.message}';
      state = state.copyWith(isLoading: false, error: msg);
      rethrow;
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      state = state.copyWith(isLoading: false, error: msg);
      rethrow;
    }
  }

  Future<void> _generateImg2Img(dio.Dio dioClient, String token, String prompt, String imageBase64, int width, int height) async {
    final cleanedBase64 = imageBase64.contains(',') ? imageBase64.split(',')[1] : imageBase64;
    final imageBytes = base64Decode(cleanedBase64);

    for (final endpoint in _img2ImgEndpoints) {
      try {
        final formData = dio.FormData.fromMap({
          'image': dio.MultipartFile.fromBytes(imageBytes, filename: 'image.png'),
          'inputs': prompt,
          'parameters': jsonEncode({
            'prompt': prompt,
            'guidance_scale': 7.5,
            'num_inference_steps': 30,
            'target_size': {'width': width, 'height': height},
          }),
        });

        final response = await dioClient.post(
          endpoint,
          options: dio.Options(
            headers: {'Authorization': 'Bearer $token'},
            responseType: dio.ResponseType.bytes,
            receiveTimeout: const Duration(seconds: 120),
          ),
          data: formData,
        );

        if (response.statusCode == 200 && response.data != null) {
          final bytes = response.data as Uint8List;
          if (_isImageResponse(bytes)) {
            await _saveAndComplete(bytes, prompt);
            return;
          }
        }
        debugPrint('Img2Img $endpoint returned ${response.statusCode}');
      } catch (e) {
        debugPrint('Img2Img endpoint $endpoint failed: $e');
        continue;
      }
    }

    throw Exception('Image editing failed. The model may be loading or your HF token may need license access. Try again in 30 seconds.');
  }

  Future<void> _generateText2Img(dio.Dio dioClient, String token, String prompt, int width, int height) async {
    final response = await dioClient.post(
      _textToImageEndpoint,
      options: dio.Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        responseType: dio.ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 120),
      ),
      data: jsonEncode({
        'inputs': prompt,
        'parameters': {'width': width, 'height': height},
      }),
    );

    if (response.statusCode == 200 && response.data != null) {
      final bytes = response.data as Uint8List;

      if (_isImageResponse(bytes)) {
        await _saveAndComplete(bytes, prompt);
        return;
      }

      if (_isErrorResponse(bytes)) {
        final errorData = jsonDecode(String.fromCharCodes(bytes));
        final errorMsg = errorData['error'] ?? 'Model is loading';
        final estimatedTime = errorData['estimated_time'];
        if (estimatedTime != null) {
          throw Exception('Model is loading, please try again in ${((estimatedTime as num).round())} seconds');
        }
        throw Exception(errorMsg);
      }
    }

    throw Exception('Image generation failed (${response.statusCode})');
  }

  bool _isImageResponse(Uint8List bytes) {
    if (bytes.length < 8) return false;
    final first8 = bytes.sublist(0, 8);
    if (first8[0] == 0x89 && first8[1] == 0x50) return true;
    if (first8[0] == 0xFF && first8[1] == 0xD8) return true;
    if (first8[0] == 0x52 && first8[1] == 0x49 && first8[2] == 0x46 && first8[3] == 0x46) return true;
    if (bytes.length > 12 && first8[0] == 0x00 && first8[1] == 0x00) return true;
    if (first8[0] == 0x47 && first8[1] == 0x49) return true;
    return false;
  }

  bool _isErrorResponse(Uint8List bytes) {
    if (bytes.isEmpty) return false;
    if (bytes[0] != 0x7B) return false;
    final text = String.fromCharCodes(bytes);
    return text.contains('"error"') || text.contains('"estimated_time"');
  }

  Future<void> _saveAndComplete(Uint8List bytes, String prompt) async {
    final base64Image = base64Encode(bytes);
    final mimeType = (bytes[0] == 0x89) ? 'image/png' : (bytes[0] == 0xFF) ? 'image/jpeg' : 'image/webp';
    final dataUrl = 'data:$mimeType;base64,$base64Image';

    await Supabase.instance.client.rpc('deduct_credit', params: {
      'p_user_id': Supabase.instance.client.auth.currentUser!.id,
      'p_cost': AppConfig.aiGenerationCreditCost,
    });

    ref.invalidate(creditsProvider);

    state = state.copyWith(
      isLoading: false,
      generatedUrl: dataUrl,
      prompt: prompt,
    );
  }

  void clearResult() {
    state = AIState();
  }
}

final aiVoiceProvider = StateNotifierProvider<AIVoiceNotifier, AIVoiceState>((ref) {
  return AIVoiceNotifier(ref);
});

class AIVoiceState {
  final bool isLoading;
  final Uint8List? audioBytes;
  final String? audioUrl;
  final String? audioMimeType;
  final String? error;
  final String? text;
  final String selectedVoice;

  AIVoiceState({
    this.isLoading = false,
    this.audioBytes,
    this.audioUrl,
    this.audioMimeType,
    this.error,
    this.text,
    this.selectedVoice = 'en-US-Neural2-F',
  });

  AIVoiceState copyWith({
    bool? isLoading,
    Uint8List? audioBytes,
    String? audioUrl,
    String? audioMimeType,
    String? error,
    String? text,
    String? selectedVoice,
  }) {
    return AIVoiceState(
      isLoading: isLoading ?? this.isLoading,
      audioBytes: audioBytes,
      audioUrl: audioUrl,
      audioMimeType: audioMimeType ?? this.audioMimeType,
      error: error,
      text: text ?? this.text,
      selectedVoice: selectedVoice ?? this.selectedVoice,
    );
  }
}

class AIVoiceNotifier extends StateNotifier<AIVoiceState> {
  AIVoiceNotifier(this.ref) : super(AIVoiceState());

  final Ref ref;

  static const _voiceLangMap = {
    'en-US-Neural2-F': 'en',
    'en-US-Neural2-J': 'en',
    'en-GB-Neural2-A': 'en-gb',
    'en-GB-Neural2-B': 'en-gb',
    'en-IN-Standard-A': 'en',
    'en-IN-Standard-B': 'en',
  };

  Future<void> generateVoice(String text) async {
    state = state.copyWith(isLoading: true, error: null, text: text);

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Please login to use AI features');

      final credits = await ref.read(creditsProvider.future);
      if (credits.totalCredits < AppConfig.aiGenerationCreditCost) {
        throw Exception('INSUFFICIENT_CREDITS');
      }

      final lang = _voiceLangMap[state.selectedVoice] ?? 'en';
      final dioClient = dio.Dio();

      if (kIsWeb) {
        await Supabase.instance.client.rpc('deduct_credit', params: {
          'p_user_id': user.id,
          'p_cost': AppConfig.aiGenerationCreditCost,
        });

        ref.invalidate(creditsProvider);

        try {
          final session = Supabase.instance.client.auth.currentSession;
          final anonKey = AppConfig.supabaseAnonKey;
          final token = session?.accessToken ?? anonKey;

          final ttsResponse = await dioClient.post(
            '${AppConfig.supabaseUrl}/functions/v1/tts-proxy',
            data: {'text': text, 'lang': lang},
            options: dio.Options(
              headers: {
                'Authorization': 'Bearer $token',
                'apikey': anonKey,
                'Content-Type': 'application/json',
              },
              responseType: dio.ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

          if (ttsResponse.statusCode == 200 && ttsResponse.data != null) {
            final audioResult = Uint8List.fromList(ttsResponse.data as List<int>);
            if (audioResult.isNotEmpty) {
              state = state.copyWith(
                isLoading: false,
                audioBytes: audioResult,
                audioMimeType: 'audio/mpeg',
                text: text,
              );
              return;
            }
          }
        } catch (_) {}

        state = state.copyWith(
          isLoading: false,
          audioUrl: 'web_speech',
          audioMimeType: 'audio/mpeg',
          text: text,
        );
      } else {
        final allBytes = <int>[];
        final sentences = _splitTextIntoChunks(text, 200);

        for (final chunk in sentences) {
          final encodedText = Uri.encodeComponent(chunk);
          final url = 'https://translate.google.com/translate_tts?ie=UTF-8&tl=$lang&client=tw-ob&q=$encodedText';

          final response = await dioClient.get(
            url,
            options: dio.Options(
              headers: {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
              },
              responseType: dio.ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

          if (response.statusCode == 200 && response.data != null) {
            allBytes.addAll(response.data as List<int>);
          }
        }

        if (allBytes.isEmpty) {
          throw Exception('Text-to-speech failed. Please try again.');
        }

        final audioResult = Uint8List.fromList(allBytes);

        await Supabase.instance.client.rpc('deduct_credit', params: {
          'p_user_id': user.id,
          'p_cost': AppConfig.aiGenerationCreditCost,
        });

        ref.invalidate(creditsProvider);

        state = state.copyWith(
          isLoading: false,
          audioBytes: audioResult,
          audioMimeType: 'audio/mpeg',
          text: text,
        );
      }
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      state = state.copyWith(isLoading: false, error: msg);
      rethrow;
    }
  }

  List<String> _splitTextIntoChunks(String text, int maxLen) {
    if (text.length <= maxLen) return [text];

    final chunks = <String>[];
    final sentences = text.split(RegExp(r'(?<=[.!?])\s+'));
    var current = '';

    for (final sentence in sentences) {
      if (current.length + sentence.length + 1 > maxLen) {
        if (current.isNotEmpty) chunks.add(current);
        current = sentence;
      } else {
        current = current.isEmpty ? sentence : '$current $sentence';
      }
    }
    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  void setVoice(String voice) {
    state = state.copyWith(selectedVoice: voice);
  }
}
