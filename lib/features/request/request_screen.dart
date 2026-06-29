import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_theme.dart';
import '../../core/config.dart';
import '../../core/error_boundary.dart';
import '../auth/auth_provider.dart';
import '../credits/credits_provider.dart';
import '../credits/low_credits_modal.dart';

class RequestScreen extends ConsumerStatefulWidget {
  const RequestScreen({super.key});

  @override
  ConsumerState<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends ConsumerState<RequestScreen> {
  final _descriptionController = TextEditingController();
  double _targetCount = 1;
  final _focusNode = FocusNode();

  int get requiredCredits => _targetCount.round();
  double get estimatedCost => _targetCount * AppConfig.pricePerImage;

  @override
  void dispose() {
    _descriptionController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final creditsAsync = ref.watch(creditsProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppTheme.primaryPurple, Color(0xFFF4A83E)]),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.add_task_rounded, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 10),
            const Text('Request Assets', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Custom Order Desk',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              'Describe exactly what assets you need and we\'ll generate them in 4K quality.',
              style: TextStyle(color: Colors.grey[400], fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 32),

            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [AppTheme.primaryPurple.withValues(alpha: 0.08), Colors.transparent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.15)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryPurple.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.description_rounded, color: AppTheme.primaryPurple, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Text('Description', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _descriptionController,
                    focusNode: _focusNode,
                    maxLines: 6,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(color: Colors.white, height: 1.5),
                    decoration: InputDecoration(
                      hintText: 'Describe the assets you need...\n\nExample: "I need 10 cyberpunk-style city background images with neon purple and blue lighting, 4K resolution, suitable for a 2D Unity platformer game."',
                      hintStyle: TextStyle(color: Colors.grey[600], height: 1.5),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.03),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppTheme.primaryPurple),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [AppTheme.accentGold.withValues(alpha: 0.06), Colors.transparent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.tune_rounded, color: AppTheme.accentGold, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Text('Target Count', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => _targetCount = (_targetCount - 1).clamp(1, 100)),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.remove_rounded, color: AppTheme.accentGold, size: 22),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${_targetCount.toInt()}',
                              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              '${_targetCount.toInt() == 1 ? 'asset' : 'assets'}',
                              style: TextStyle(color: Colors.grey[500], fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _targetCount = (_targetCount + 1).clamp(1, 100)),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.add_rounded, color: AppTheme.accentGold, size: 22),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: AppTheme.accentGold,
                      inactiveTrackColor: AppTheme.accentGold.withValues(alpha: 0.15),
                      thumbColor: AppTheme.accentGold,
                      overlayColor: AppTheme.accentGold.withValues(alpha: 0.12),
                      trackHeight: 6,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
                    ),
                    child: Slider(
                      value: _targetCount,
                      min: 1,
                      max: 100,
                      divisions: 99,
                      onChanged: (v) => setState(() => _targetCount = v.roundToDouble()),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('1', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                      Text('50', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                      Text('100', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [Colors.greenAccent.withValues(alpha: 0.06), Colors.transparent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.greenAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.receipt_long_rounded, color: Colors.greenAccent, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Text('Cost Estimate', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _EstimateRow(label: 'Assets requested', value: '${_targetCount.toInt()}'),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _EstimateRow(label: 'Credits required', value: '$requiredCredits'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _EstimateRow(label: 'Cost', value: '${AppConfig.currencySymbol}${estimatedCost.toInt()}'),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: creditsAsync.when(
                          data: (credits) => _EstimateRow(
                            label: 'Your balance',
                            value: '${credits.totalCredits}',
                            valueColor: credits.totalCredits >= requiredCredits ? Colors.greenAccent : Colors.redAccent,
                          ),
                          loading: () => _EstimateRow(label: 'Your balance', value: '...'),
                          error: (_, __) => _EstimateRow(label: 'Your balance', value: '--'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),
            ElevatedButton(
              onPressed: user == null
                  ? () => context.push('/login')
                  : creditsAsync.when(
                      data: (credits) => credits.totalCredits < requiredCredits
                          ? () => LowCreditsModal.show(
                              context: context,
                              requiredCredits: requiredCredits,
                              currentCredits: credits.totalCredits,
                            )
                          : _descriptionController.text.trim().isEmpty
                              ? () => showErrorToast(context, 'Please describe the assets you need')
                              : () async {
                                  try {
                                    showSuccessToast(context, 'Request submitted! We\'ll notify you when ready.');
                                    _descriptionController.clear();
                                    setState(() => _targetCount = 1);
                                  } catch (e) {
                                    showErrorToast(context, e.toString().replaceAll('Exception: ', ''));
                                  }
                                },
                      loading: () => null,
                      error: (_, __) => null,
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 8,
                shadowColor: AppTheme.primaryPurple.withValues(alpha: 0.4),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(user == null ? Icons.login_rounded : Icons.send_rounded, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    user == null ? 'Login to Submit' : 'Submit Request',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
            ),
            if (user != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: creditsAsync.when(
                  data: (credits) => Text(
                    credits.totalCredits < requiredCredits
                        ? 'Insufficient credits. You need $requiredCredits but have ${credits.totalCredits}.'
                        : 'You have enough credits. Your request will be queued immediately.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: credits.totalCredits >= requiredCredits ? Colors.greenAccent : Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ),
          ],
        ).animate().fade(duration: 400.ms).slideY(begin: 0.05),
      ),
    );
  }
}

class _EstimateRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _EstimateRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}


