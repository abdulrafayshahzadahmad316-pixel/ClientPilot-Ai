import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/config.dart';

class PaymentService {
  static void initiateCheckout({
    required BuildContext context,
    required double amount,
    required String description,
    required VoidCallback onSuccess,
    required VoidCallback onError,
  }) {
    _showPaymentSheet(
      context: context,
      amount: amount,
      description: description,
      onSuccess: onSuccess,
      onError: onError,
    );
  }

  static void _showPaymentSheet({
    required BuildContext context,
    required double amount,
    required String description,
    required VoidCallback onSuccess,
    required VoidCallback onError,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _PaymentSheet(
        amount: amount,
        description: description,
        onSuccess: () {
          Navigator.pop(ctx);
          onSuccess();
        },
        onError: () {
          Navigator.pop(ctx);
          onError();
        },
      ),
    );
  }
}

class _PaymentSheet extends StatefulWidget {
  final double amount;
  final String description;
  final VoidCallback onSuccess;
  final VoidCallback onError;

  const _PaymentSheet({
    required this.amount,
    required this.description,
    required this.onSuccess,
    required this.onError,
  });

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  String _selectedMethod = 'razorpay';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
            alignment: Alignment.center,
          ),
          const Text(
            'Payment',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            widget.description,
            style: TextStyle(color: Colors.grey[400]),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.glassmorphism(radius: 16, opacity: 0.06),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Amount', style: TextStyle(color: Colors.grey, fontSize: 16)),
                Text(
                  '${AppConfig.currencySymbol}${widget.amount.toInt()}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Payment Method', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          _PaymentMethodOption(
            icon: Icons.account_balance_rounded,
            name: 'Razorpay',
            description: 'UPI, Cards, Net Banking',
            selected: _selectedMethod == 'razorpay',
            onTap: () => setState(() => _selectedMethod = 'razorpay'),
          ),
          const SizedBox(height: 8),
          _PaymentMethodOption(
            icon: Icons.credit_card_rounded,
            name: 'Stripe',
            description: 'Credit / Debit Card',
            selected: _selectedMethod == 'stripe',
            onTap: () => setState(() => _selectedMethod = 'stripe'),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              widget.onSuccess();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              'Pay ${AppConfig.currencySymbol}${widget.amount.toInt()}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodOption extends StatelessWidget {
  final IconData icon;
  final String name;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentMethodOption({
    required this.icon,
    required this.name,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryPurple.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.primaryPurple : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? AppTheme.primaryPurple.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: selected ? AppTheme.primaryPurple : Colors.grey, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: TextStyle(color: selected ? Colors.white : Colors.grey[300], fontWeight: FontWeight.w600)),
                  Text(description, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppTheme.primaryPurple : Colors.grey,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
