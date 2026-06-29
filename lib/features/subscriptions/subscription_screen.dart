import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/app_theme.dart';
import 'subscription_provider.dart';

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subAsync = ref.watch(subscriptionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plans & Pricing'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Choose Your Plan',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              'Unlock premium features & unlimited downloads',
              style: TextStyle(color: Colors.grey[400], fontSize: 14),
            ),
            const SizedBox(height: 32),
            ...subscriptionTiers.map((tier) => _TierCard(
              tier: tier,
              isCurrentPlan: subAsync.when(
                data: (sub) => sub.tier == tier.id && sub.isActive,
                loading: () => false,
                error: (_, __) => false,
              ),
              currentSub: subAsync.when(
                data: (sub) => sub,
                loading: () => null,
                error: (_, __) => null,
              ),
            ).animate().fade(duration: 400.ms).slideY(begin: 0.2)),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.glassmorphism(radius: 20, opacity: 0.06),
              child: Column(
                children: [
                  const Icon(Icons.security_rounded, size: 32, color: AppTheme.primaryPurple),
                  const SizedBox(height: 12),
                  const Text(
                    'Secure Payment',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'All payments are processed securely via Razorpay. Cancel anytime.',
                    style: TextStyle(color: Colors.grey[400], fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TierCard extends StatelessWidget {
  final TierInfo tier;
  final bool isCurrentPlan;
  final SubscriptionInfo? currentSub;

  const _TierCard({required this.tier, required this.isCurrentPlan, this.currentSub});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: tier.isPopular
            ? LinearGradient(
                colors: [
                  AppTheme.primaryPurple.withValues(alpha: 0.15),
                  AppTheme.bgCard,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: tier.isPopular ? null : AppTheme.bgCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isCurrentPlan
              ? AppTheme.primaryPurple
              : tier.isPopular
                  ? AppTheme.accentGold.withValues(alpha: 0.3)
                  : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tier.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
              if (tier.isPopular)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('POPULAR', style: TextStyle(color: AppTheme.accentGold, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                tier.priceLabel,
                style: TextStyle(
                  fontSize: tier.price > 0 ? 32 : 24,
                  fontWeight: FontWeight.bold,
                  color: tier.price > 0 ? Colors.white : Colors.grey,
                ),
              ),
              if (tier.price > 0)
                const Padding(
                  padding: EdgeInsets.only(bottom: 6, left: 4),
                  child: Text('/month', style: TextStyle(color: Colors.grey, fontSize: 14)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          ...tier.features.map((feature) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 18, color: tier.isPopular ? AppTheme.accentGold : Colors.greenAccent),
                const SizedBox(width: 10),
                Text(feature, style: TextStyle(color: Colors.grey[300], fontSize: 13)),
              ],
            ),
          )),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isCurrentPlan ? null : () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: tier.isPopular ? AppTheme.primaryPurple : Colors.white.withValues(alpha: 0.1),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                side: tier.isPopular ? BorderSide.none : BorderSide(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: Text(
                isCurrentPlan ? 'Current Plan' : tier.price == 0 ? 'Get Started' : 'Subscribe Now',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
