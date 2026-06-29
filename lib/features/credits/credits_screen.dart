import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../core/config.dart';
import 'credits_provider.dart';

class CreditsScreen extends ConsumerWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final creditsAsync = ref.watch(creditsProvider);
    final historyAsync = ref.watch(creditHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Credits & Ledger'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            creditsAsync.when(
              data: (credits) => Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primaryPurple, Color(0xFF4A28B0)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryPurple.withValues(alpha: 0.4),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Text('Available Credits', style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 8),
                    Text(
                      '${credits.totalCredits}',
                      style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _MiniBadge(label: '${credits.balance} purchased', color: AppTheme.accentGold),
                        const SizedBox(width: 8),
                        _MiniBadge(label: '${credits.freeDownloads} free', color: Colors.greenAccent),
                      ],
                    ),
                  ],
                ),
              ).animate().fade().slideY(begin: -0.2),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Container(
                padding: const EdgeInsets.all(28),
                decoration: AppTheme.glassmorphism(),
                child: const Text('Could not load credits', style: TextStyle(color: Colors.grey)),
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Transaction Ledger',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              'Every debit, credit, and referral reward logged immutably.',
              style: TextStyle(color: Colors.grey[500], fontSize: 13),
            ),
            const SizedBox(height: 20),
            historyAsync.when(
              data: (transactions) => transactions.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(40),
                      decoration: AppTheme.glassmorphism(),
                      child: Column(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 56, color: Colors.grey[700]),
                          const SizedBox(height: 16),
                          Text('No transactions yet', style: TextStyle(color: Colors.grey[500], fontSize: 15)),
                          const SizedBox(height: 4),
                          Text('Start by purchasing assets or referring a friend', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                        ],
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: transactions.length,
                      itemBuilder: (_, i) => _TransactionTile(transaction: transactions[i]),
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final Map<String, dynamic> transaction;

  const _TransactionTile({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final type = transaction['type'] as String? ?? '';
    final creditsAdded = transaction['credits_added'] as int? ?? 0;
    final status = transaction['status'] as String? ?? 'completed';
    final description = transaction['description'] as String? ?? type;
    final createdAt = transaction['created_at'] as String? ?? '';
    final amount = (transaction['amount'] as num?)?.toDouble() ?? 0.0;
    final isCredit = creditsAdded >= 0;

    IconData icon;
    Color color;
    String label;
    switch (type) {
      case 'credit_purchase':
        icon = Icons.add_circle_outline;
        color = Colors.greenAccent;
        label = 'Credit Purchase';
        break;
      case 'subscription':
        icon = Icons.star_rounded;
        color = AppTheme.accentGold;
        label = 'Subscription';
        break;
      case 'referral_bonus':
        icon = Icons.share_rounded;
        color = Colors.blueAccent;
        label = 'Referral Link Activation — Reward Credit';
        break;
      case 'image_download':
        icon = Icons.download_rounded;
        color = AppTheme.primaryPurple;
        label = 'AI Generation';
        break;
      default:
        icon = Icons.receipt_rounded;
        color = Colors.grey;
        label = description;
    }

    final formattedDate = createdAt.isNotEmpty
        ? DateFormat('MMM dd, yyyy · HH:mm').format(DateTime.parse(createdAt).toLocal())
        : '';
    final txHash = transaction['id'] as String? ?? '';
    final shortHash = txHash.length >= 8 ? txHash.substring(0, 8) : txHash;

    Color statusColor;
    IconData statusIcon;
    switch (status) {
      case 'pending':
        statusColor = AppTheme.accentGold;
        statusIcon = Icons.schedule_rounded;
        break;
      case 'failed':
        statusColor = Colors.redAccent;
        statusIcon = Icons.cancel_rounded;
        break;
      case 'refunded':
        statusColor = Colors.orangeAccent;
        statusIcon = Icons.undo_rounded;
        break;
      default:
        statusColor = Colors.greenAccent;
        statusIcon = Icons.check_circle_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassmorphism(radius: 16, opacity: 0.04),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                    Text(
                      label,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    if (formattedDate.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(formattedDate, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                    ],
                    if (shortHash.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.tag_rounded, size: 10, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text('#$shortHash', style: TextStyle(color: Colors.grey[600], fontSize: 10, fontFamily: 'monospace')),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isCredit ? '+' : ''}$creditsAdded',
                    style: TextStyle(
                      color: isCredit ? Colors.greenAccent : Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  if (amount > 0)
                    Text(
                      '${AppConfig.currencySymbol}${amount.toInt()}',
                      style: TextStyle(color: Colors.grey[500], fontSize: 11),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(statusIcon, size: 12, color: statusColor),
              const SizedBox(width: 4),
              Text(
                status[0].toUpperCase() + status.substring(1),
                style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600),
              ),
              if (description != label && description != type) ...[
                const Spacer(),
                Text(description, style: TextStyle(color: Colors.grey[600], fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
