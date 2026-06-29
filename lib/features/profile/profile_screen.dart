import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_theme.dart';
import '../auth/auth_provider.dart';
import '../credits/credits_provider.dart';
import '../referral/referral_banner.dart';
import '../subscriptions/subscription_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final subAsync = ref.watch(subscriptionProvider);
    final analyticsAsync = ref.watch(userAnalyticsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primaryPurple, Color(0xFF4A28B0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white24),
                    child: const CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.white12,
                      child: Icon(Icons.person, size: 40, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user?.userMetadata?['username'] ?? 'Audopix User',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Text(user?.email ?? '', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 16),
                  subAsync.when(
                    data: (sub) {
                      if (sub.isActive) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(color: AppTheme.accentGold.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, size: 16, color: AppTheme.accentGold),
                              const SizedBox(width: 6),
                              Text(
                                '${sub.tier == 'business_pro' ? 'Business' : 'Starter'} Pro',
                                style: const TextStyle(color: AppTheme.accentGold, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ).animate().fade().slideY(begin: -0.2),
            const SizedBox(height: 24),
            analyticsAsync.when(
              data: (analytics) => Container(
                padding: const EdgeInsets.all(20),
                decoration: AppTheme.glassmorphism(radius: 20, opacity: 0.06),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: AppTheme.primaryPurple.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.analytics_rounded, color: AppTheme.primaryPurple, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Text('Your Analytics', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(child: _MetricCard(
                          icon: Icons.collections_rounded,
                          label: 'Total Assets',
                          value: '${analytics['totalAssets']}',
                          color: AppTheme.primaryPurple,
                        )),
                        const SizedBox(width: 12),
                        Expanded(child: _MetricCard(
                          icon: Icons.auto_awesome_rounded,
                          label: 'AI Credits',
                          value: '${analytics['availableCredits']}',
                          color: AppTheme.accentGold,
                        )),
                        const SizedBox(width: 12),
                        Expanded(child: _MetricCard(
                          icon: Icons.share_rounded,
                          label: 'Share Earnings',
                          value: '+${analytics['shareEarnings']}',
                          color: Colors.greenAccent,
                        )),
                      ],
                    ),
                  ],
                ),
              ),
              loading: () => Container(
                padding: const EdgeInsets.all(20),
                decoration: AppTheme.glassmorphism(radius: 20, opacity: 0.06),
                child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            _ActionTile(
              icon: Icons.store_rounded, title: 'Asset Store', subtitle: 'Browse & purchase premium assets',
              color: AppTheme.primaryPurple, onTap: () => context.push('/store'),
            ),
            const SizedBox(height: 12),
            _ActionTile(
              icon: Icons.star_rounded, title: 'Subscription', subtitle: 'Manage your plan & billing',
              color: AppTheme.accentGold, onTap: () => context.push('/subscription'),
            ),
            const SizedBox(height: 12),
            _ActionTile(
              icon: Icons.history_rounded, title: 'Transaction Ledger', subtitle: 'View your complete transaction history',
              color: Colors.blueAccent, onTap: () => context.push('/credits'),
            ),
            const SizedBox(height: 12),
            _ActionTile(
              icon: Icons.vpn_key_rounded, title: 'API Settings', subtitle: 'Add your Hugging Face API key for AI generation',
              color: Colors.tealAccent, onTap: () => context.push('/api-keys'),
            ),
            const SizedBox(height: 16),
            const ReferralBanner(),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                await ref.read(authProvider.notifier).signOut();
                if (context.mounted) context.go('/');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
                foregroundColor: Colors.redAccent,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                side: const BorderSide(color: Colors.redAccent),
              ),
              child: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MetricCard({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 10), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ActionTile({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.glassmorphism(radius: 16, opacity: 0.04),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                  Text(subtitle, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey[600]),
          ],
        ),
      ),
    );
  }
}
