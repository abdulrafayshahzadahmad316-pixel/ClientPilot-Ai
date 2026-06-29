import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SubscriptionInfo {
  final String? tier;
  final String status;
  final DateTime? expiresAt;

  SubscriptionInfo({this.tier, this.status = '', this.expiresAt});

  bool get isActive => status == 'active' || status == 'trialing';
  bool get isPro => isActive && tier == 'starter_pro';
  bool get isBusiness => isActive && tier == 'business_pro';

  factory SubscriptionInfo.fromJson(Map<String, dynamic> json) {
    return SubscriptionInfo(
      tier: json['tier'] as String?,
      status: json['status'] as String? ?? '',
      expiresAt: json['expires_at'] != null ? DateTime.tryParse(json['expires_at'] as String) : null,
    );
  }
}

final subscriptionProvider = FutureProvider<SubscriptionInfo>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return SubscriptionInfo();

  final response = await Supabase.instance.client
      .from('subscriptions')
      .select()
      .eq('user_id', user.id)
      .maybeSingle();

  if (response == null) return SubscriptionInfo();
  return SubscriptionInfo.fromJson(response);
});

class TierInfo {
  final String name;
  final String id;
  final double price;
  final String priceLabel;
  final List<String> features;
  final bool isPopular;
  final Color color;

  const TierInfo({
    required this.name,
    required this.id,
    required this.price,
    required this.priceLabel,
    required this.features,
    this.isPopular = false,
    this.color = const Color(0xFF6C3EF4),
  });
}

const subscriptionTiers = [
  TierInfo(
    name: 'Free',
    id: 'free',
    price: 0,
    priceLabel: 'Free',
    features: [
      '3 daily downloads',
      'Basic AI generation',
      'Standard quality',
      'Community access',
    ],
    color: Color(0xFF9E9E9E),
  ),
  TierInfo(
    name: 'Starter Pro',
    id: 'starter_pro',
    price: 299,
    priceLabel: '₹299/mo',
    features: [
      '50 daily downloads',
      'Unlimited AI generation',
      '4K quality assets',
      'Priority support',
      'Early access to new assets',
    ],
    isPopular: true,
    color: Color(0xFF6C3EF4),
  ),
  TierInfo(
    name: 'Business Pro',
    id: 'business_pro',
    price: 999,
    priceLabel: '₹999/mo',
    features: [
      '200 daily downloads',
      'Unlimited AI generation',
      '4K + 8K quality assets',
      'Dedicated support',
      'Commercial license',
      'Team collaboration',
      'API access',
    ],
    color: Color(0xFFF4A83E),
  ),
];
