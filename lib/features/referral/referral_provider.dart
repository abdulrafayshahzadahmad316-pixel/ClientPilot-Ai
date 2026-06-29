import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config.dart';

final referralCodeProvider = FutureProvider<String>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return '';

  final existing = await Supabase.instance.client
      .from('referrals')
      .select('referral_code')
      .eq('referrer_id', user.id)
      .maybeSingle();

  if (existing != null) return existing['referral_code'] as String;

  final code = _generateCode(user.id);
  await Supabase.instance.client.from('referrals').insert({
    'referrer_id': user.id,
    'referral_code': code,
  });

  return code;
});

final referralStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return {};

  final referrals = await Supabase.instance.client
      .from('referrals')
      .select('credited')
      .eq('referrer_id', user.id);

  final list = referrals as List;
  final total = list.length;
  final credited = list.where((r) => r['credited'] == true).length;

  return {
    'total': total,
    'credited': credited,
    'pending': total - credited,
    'earned': credited * AppConfig.referralBonusDownloads,
  };
});

String _generateCode(String userId) {
  final hash = userId.hashCode.abs();
  final chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final code = List.generate(8, (i) => chars[(hash >> (i * 3)) % chars.length]).join();
  return code;
}
