import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserApiKeys {
  final String? huggingfaceToken;

  UserApiKeys({this.huggingfaceToken});

  bool get hasHuggingFace => huggingfaceToken != null && huggingfaceToken!.isNotEmpty;
}

final userApiKeysProvider = FutureProvider<UserApiKeys>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return UserApiKeys();

  try {
    final response = await Supabase.instance.client
        .from('user_api_keys')
        .select('huggingface_token')
        .eq('user_id', user.id)
        .maybeSingle();

    if (response == null) return UserApiKeys();
    return UserApiKeys(huggingfaceToken: response['huggingface_token']);
  } catch (e) {
    return UserApiKeys();
  }
});

final apiKeyNotifierProvider = StateNotifierProvider<ApiKeyNotifier, AsyncValue<UserApiKeys>>((ref) {
  return ApiKeyNotifier(ref);
});

class ApiKeyNotifier extends StateNotifier<AsyncValue<UserApiKeys>> {
  ApiKeyNotifier(this.ref) : super(const AsyncValue.loading()) {
    _load();
  }

  final Ref ref;

  Future<void> _load() async {
    final keys = await ref.read(userApiKeysProvider.future);
    state = AsyncValue.data(keys);
  }

  Future<void> saveHuggingFaceToken(String token) async {
    state = const AsyncValue.loading();
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      final trimmed = token.trim();
      if (trimmed.isEmpty) throw Exception('Token cannot be empty');

      final existing = await Supabase.instance.client
          .from('user_api_keys')
          .select('id')
          .eq('user_id', user.id)
          .maybeSingle();

      if (existing != null) {
        await Supabase.instance.client
            .from('user_api_keys')
            .update({
              'huggingface_token': trimmed,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('user_id', user.id);
      } else {
        await Supabase.instance.client.from('user_api_keys').insert({
          'user_id': user.id,
          'huggingface_token': trimmed,
        });
      }

      ref.invalidate(userApiKeysProvider);
      state = AsyncValue.data(UserApiKeys(huggingfaceToken: trimmed));
    } catch (e) {
      state = AsyncValue.data(UserApiKeys());
      rethrow;
    }
  }

  Future<void> removeHuggingFaceToken() async {
    state = const AsyncValue.loading();
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      await Supabase.instance.client
          .from('user_api_keys')
          .update({
            'huggingface_token': null,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('user_id', user.id);

      ref.invalidate(userApiKeysProvider);
      state = AsyncValue.data(UserApiKeys());
    } catch (e) {
      state = AsyncValue.data(UserApiKeys());
      rethrow;
    }
  }
}
