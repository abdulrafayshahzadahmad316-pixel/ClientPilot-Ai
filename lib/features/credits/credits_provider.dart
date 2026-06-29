import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config.dart';
import '../auth/auth_provider.dart';

class CreditBalance {
  final int balance;
  final int freeDownloads;

  CreditBalance({this.balance = 0, this.freeDownloads = 0});

  int get totalCredits => balance + freeDownloads;

  factory CreditBalance.fromJson(Map<String, dynamic> json) {
    return CreditBalance(
      balance: (json['balance'] as int?) ?? 0,
      freeDownloads: (json['free_downloads'] as int?) ?? 0,
    );
  }
}

final creditsProvider = FutureProvider.autoDispose<CreditBalance>((ref) async {
  final authState = ref.watch(authProvider);
  final user = authState.user;
  if (user == null) return CreditBalance();

  final response = await Supabase.instance.client
      .from('credits')
      .select('balance, free_downloads')
      .eq('user_id', user.id)
      .maybeSingle();

  if (response == null) return CreditBalance();
  return CreditBalance.fromJson(response);
});

final creditHistoryProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return [];

  final response = await Supabase.instance.client
      .from('transactions')
      .select()
      .eq('user_id', user.id)
      .order('created_at', ascending: false)
      .limit(100);

  return (response as List).cast<Map<String, dynamic>>();
});

final totalAssetsOwnedProvider = FutureProvider.autoDispose<int>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return 0;

  final response = await Supabase.instance.client
      .from('downloads')
      .select('id')
      .eq('user_id', user.id);

  return (response as List).length;
});

final shareEarningsProvider = FutureProvider.autoDispose<int>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return 0;

  final response = await Supabase.instance.client
      .from('transactions')
      .select('credits_added')
      .eq('user_id', user.id)
      .eq('type', 'referral_bonus');

  final list = response as List;
  int total = 0;
  for (final tx in list) {
    total += (tx['credits_added'] as int?) ?? 0;
  }
  return total;
});

final canUseAIFeature = FutureProvider.autoDispose<bool>((ref) async {
  final credits = await ref.watch(creditsProvider.future);
  return credits.totalCredits >= AppConfig.aiGenerationCreditCost;
});

final userAnalyticsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final totalAssets = await ref.watch(totalAssetsOwnedProvider.future);
  final credits = await ref.watch(creditsProvider.future);
  final shareEarnings = await ref.watch(shareEarningsProvider.future);

  return {
    'totalAssets': totalAssets,
    'availableCredits': credits.totalCredits,
    'shareEarnings': shareEarnings,
  };
});
