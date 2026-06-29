import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final authProvider = StateNotifierProvider<AuthNotifier, AudopixAuthState>((ref) {
  return AuthNotifier();
});

final isAdminProvider = FutureProvider<bool>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return false;
  
  final response = await Supabase.instance.client
      .from('profiles')
      .select('is_admin')
      .eq('id', user.id)
      .maybeSingle();
      
  if (response == null) return false;
  return response['is_admin'] == true;
});

class AudopixAuthState {
  final User? user;
  final bool isLoading;
  final String? error;

  AudopixAuthState({this.user, this.isLoading = false, this.error});

  AudopixAuthState copyWith({User? user, bool? isLoading, String? error}) {
    return AudopixAuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AudopixAuthState> {
  AuthNotifier() : super(AudopixAuthState()) {
    _tryInit();
  }

  void _tryInit() {
    try {
      state = AudopixAuthState(user: Supabase.instance.client.auth.currentUser);
      _listenToAuthChanges();
    } catch (_) {
      // Supabase not initialized; run without auth
    }
  }

  void _listenToAuthChanges() {
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      state = state.copyWith(user: data.session?.user, isLoading: false);
    });
  }

  Future<void> signUp(String email, String password, String username) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        data: {'username': username},
      );
      state = state.copyWith(isLoading: false);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('sending email') || msg.contains('send email') || msg.contains('confirmation email')) {
        state = state.copyWith(
          isLoading: false,
          error: 'Unable to send verification email. Please contact support.',
        );
      } else if (msg.contains('already registered') || msg.contains('already exists') || msg.contains('duplicate')) {
        state = state.copyWith(isLoading: false, error: 'An account with this email already exists.');
      } else if (msg.contains('rate') || msg.contains('too many')) {
        state = state.copyWith(isLoading: false, error: 'Too many attempts. Please wait a moment and try again.');
      } else {
        state = state.copyWith(isLoading: false, error: e.message);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'An unexpected error occurred. Please try again.');
    }
  }

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user != null && response.user!.emailConfirmedAt == null) {
        await Supabase.instance.client.auth.signOut();
        state = AudopixAuthState(
          user: null,
          isLoading: false,
          error: 'Please verify your email before logging in.',
        );
        return;
      }
      state = state.copyWith(user: response.user, isLoading: false);
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'An unexpected error occurred');
    }
  }

  Future<void> signOut() async {
    await Supabase.instance.client.auth.signOut();
    state = AudopixAuthState(user: null, isLoading: false, error: null);
  }

  Future<void> resetPassword(String email) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'https://audopix.netlify.app/reset-password'
      );
      state = state.copyWith(isLoading: false);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('rate') || msg.contains('too many') || msg.contains('sending')) {
        state = state.copyWith(isLoading: false, error: 'Please wait 60 seconds before requesting another reset email.');
      } else {
        state = state.copyWith(isLoading: false, error: e.message);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'An unexpected error occurred');
    }
  }

  Future<void> signInWithOtp(String email) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await Supabase.instance.client.auth.signInWithOtp(
        email: email,
        shouldCreateUser: true,
      );
      state = state.copyWith(isLoading: false);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('rate') || msg.contains('too many') || msg.contains('sending')) {
        state = state.copyWith(isLoading: false, error: 'Please wait 60 seconds before requesting another code.');
      } else {
        state = state.copyWith(isLoading: false, error: e.message);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'An unexpected error occurred');
    }
  }

  Future<void> verifyOtp(String email, String token) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await Supabase.instance.client.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.email, // email type for 6-digit OTP codes
      );
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'An unexpected error occurred');
    }
  }

  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : 'io.supabase.flutter://callback',
        authScreenLaunchMode: LaunchMode.platformDefault,
      );
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, error: 'Auth Error: ${e.message}');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Unexpected Error: $e');
    }
  }
}
