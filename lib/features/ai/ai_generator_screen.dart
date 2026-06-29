import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/app_theme.dart';
import '../../core/config.dart';
import '../../core/error_boundary.dart';
import '../credits/credits_provider.dart';
import '../credits/low_credits_modal.dart';
import '../gallery/web_download_helper.dart' if (dart.library.html) '../gallery/web_download_helper_web.dart';
import 'ai_provider.dart';

class AIGeneratorScreen extends ConsumerStatefulWidget {
  const AIGeneratorScreen({super.key});

  @override
  ConsumerState<AIGeneratorScreen> createState() => _AIGeneratorScreenState();
}

class _AIGeneratorScreenState extends ConsumerState<AIGeneratorScreen> with SingleTickerProviderStateMixin {
  final _promptController = TextEditingController();
  final _scrollController = ScrollController();
  bool _showFull = false;
  bool _showResult = false;
  int _selectedRatioIndex = 0;
  String? _uploadedImageBase64;
  String? _uploadedImageName;
  double _strength = 0.7;
  late AnimationController _tabController;

  final _suggestions = [
    'A mystical forest with glowing neon mushrooms',
    'Cyberpunk cityscape at sunset with flying cars',
    'Abstract geometric patterns with gold accents',
    'Space nebula with vibrant purple and blue clouds',
    'Underwater temple with bioluminescent coral',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  }

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048);
      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        final base64String = base64Encode(bytes);
        setState(() {
          _uploadedImageBase64 = base64String;
          _uploadedImageName = pickedFile.name;
        });
      }
    } catch (e) {
      if (mounted) {
        showErrorToast(context, 'Failed to pick image: $e');
      }
    }
  }

  void _removeImage() {
    setState(() {
      _uploadedImageBase64 = null;
      _uploadedImageName = null;
    });
  }

  Future<void> _downloadImage(String dataUrl) async {
    try {
      final bytes = base64Decode(dataUrl.split(',')[1]);
      final fileName = 'audopix_${DateTime.now().millisecondsSinceEpoch}.png';

      if (kIsWeb) {
        await triggerWebDownload(dataUrl, fileName);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Download started!'), backgroundColor: Colors.green),
          );
        }
      } else {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes);

        await Gal.putImage(file.path, album: 'Audopix');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Saved to gallery!'), backgroundColor: Colors.green),
          );
        }

        await file.delete();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final aiState = ref.watch(aiImageGenerationProvider);
    final creditsAsync = ref.watch(creditsProvider);
    final currentMode = ref.watch(aiModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppTheme.primaryPurple, AppTheme.primaryLight]),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.auto_awesome, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 10),
            const Text('AI Studio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
          ],
        ),
        actions: [
          creditsAsync.when(
            data: (credits) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: credits.totalCredits >= AppConfig.aiGenerationCreditCost
                      ? Colors.greenAccent.withValues(alpha: 0.15)
                      : AppTheme.accentGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome,
                      size: 14,
                      color: credits.totalCredits >= AppConfig.aiGenerationCreditCost
                          ? Colors.greenAccent
                          : AppTheme.accentGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${credits.totalCredits}',
                      style: TextStyle(
                        color: credits.totalCredits >= AppConfig.aiGenerationCreditCost
                            ? Colors.greenAccent
                            : AppTheme.accentGold,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'What would you like to create?',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              'Describe your vision and let AI bring it to life',
              style: TextStyle(color: Colors.grey[400], fontSize: 14),
            ),
            const SizedBox(height: 24),
            _buildModeTabs(),
            const SizedBox(height: 24),
            if (currentMode == AIMode.imageToImage) ...[
              _buildImageUploader(),
              const SizedBox(height: 16),
              if (_uploadedImageBase64 != null) ...[
                _buildStrengthSlider(),
                const SizedBox(height: 16),
              ],
            ],
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: _showFull ? 200 : 60,
              child: TextField(
                controller: _promptController,
                onTap: () => setState(() => _showFull = true),
                maxLines: null,
                expands: _showFull,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  hintText: currentMode == AIMode.imageToImage
                      ? 'Describe how to modify the image...'
                      : 'A mystical cyberpunk city with neon lights...',
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppTheme.primaryPurple),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!_showFull)
              SizedBox(
                height: 36,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _suggestions.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(_suggestions[i], style: const TextStyle(fontSize: 11)),
                      onPressed: () {
                        _promptController.text = _suggestions[i];
                        setState(() => _showFull = true);
                      },
                      backgroundColor: Colors.white.withValues(alpha: 0.06),
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      labelStyle: const TextStyle(color: Colors.grey),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Text('Aspect Ratio', style: TextStyle(color: Colors.grey[400], fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: imageRatios.length,
                itemBuilder: (_, i) {
                  final ar = imageRatios[i];
                  final selected = _selectedRatioIndex == i;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedRatioIndex = i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primaryPurple.withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? AppTheme.primaryPurple : Colors.white.withValues(alpha: 0.08),
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(ar.icon, style: TextStyle(color: selected ? AppTheme.primaryPurple : Colors.grey, fontSize: 16)),
                          const SizedBox(width: 6),
                          Text(ar.label, style: TextStyle(
                            color: selected ? Colors.white : Colors.grey,
                            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 13,
                          )),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: aiState.isLoading
                  ? null
                  : () async {
                      final prompt = _promptController.text.trim();
                      if (prompt.isEmpty) {
                        showErrorToast(context, 'Please describe what you want to create');
                        return;
                      }

                      if (currentMode == AIMode.imageToImage && _uploadedImageBase64 == null) {
                        showErrorToast(context, 'Please upload an image first');
                        return;
                      }

                      try {
                        await ref.read(aiImageGenerationProvider.notifier).generateImage(
                          prompt,
                          width: imageRatios[_selectedRatioIndex].width,
                          height: imageRatios[_selectedRatioIndex].height,
                          imageBase64: currentMode == AIMode.imageToImage ? _uploadedImageBase64 : null,
                          strength: _strength,
                        );
                        if (mounted) {
                          setState(() => _showResult = true);
                          _scrollController.animateTo(
                            _scrollController.position.maxScrollExtent,
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOut,
                          );
                        }
                      } catch (e) {
                        final msg = e.toString().replaceAll('Exception: ', '');
                        if (msg.contains('INSUFFICIENT_CREDITS')) {
                          final credits = await ref.read(creditsProvider.future);
                          if (mounted) {
                            LowCreditsModal.show(
                              context: context,
                              requiredCredits: AppConfig.aiGenerationCreditCost,
                              currentCredits: credits.totalCredits,
                            );
                          }
                        } else if (msg.contains('NO_API_KEY')) {
                          if (mounted) {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: AppTheme.bgCard,
                                title: const Text('API Key Required', style: TextStyle(color: Colors.white)),
                                content: const Text(
                                  'Add your Hugging Face API key in Dashboard → API Settings to generate images.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      context.push('/api-keys');
                                    },
                                    child: const Text('Add API Key', style: TextStyle(color: AppTheme.primaryPurple)),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                                  ),
                                ],
                              ),
                            );
                          }
                        } else if (mounted) {
                          showErrorToast(context, msg);
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 8,
                shadowColor: AppTheme.primaryPurple.withValues(alpha: 0.4),
              ),
              child: aiState.isLoading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                        SizedBox(width: 12),
                        Text('Generating...', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          currentMode == AIMode.imageToImage ? Icons.edit_rounded : Icons.auto_awesome_rounded,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          currentMode == AIMode.imageToImage ? 'Transform Image' : 'Generate Art',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            creditsAsync.when(
              data: (credits) => Text(
                'Cost: ${AppConfig.aiGenerationCreditCost} credit per generation | Available: ${credits.totalCredits}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            if (_showResult || aiState.generatedUrl != null) ...[
              const SizedBox(height: 32),
              const Text('Generated Art', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 16),
              AspectRatio(
                aspectRatio: imageRatios[_selectedRatioIndex].ratio,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [AppTheme.primaryPurple.withValues(alpha: 0.2), AppTheme.bgCard],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: AppTheme.primaryPurple.withValues(alpha: 0.3)),
                  ),
                  child: aiState.isLoading
                      ? const Center(child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: AppTheme.primaryPurple),
                            SizedBox(height: 16),
                            Text('Crafting your vision...', style: TextStyle(color: Colors.grey)),
                          ],
                        ))
                      : aiState.generatedUrl != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: aiState.generatedUrl!.startsWith('data:')
                                  ? Image.memory(
                                      base64Decode(aiState.generatedUrl!.split(',')[1]),
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity,
                                    )
                                  : Image.network(
                                      aiState.generatedUrl!,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity,
                                    ),
                            )
                          : Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: Colors.greenAccent.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.check_circle_rounded, size: 48, color: Colors.greenAccent),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text('Generation complete!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 8),
                                  Text(
                                    '"${_promptController.text.length > 40 ? '${_promptController.text.substring(0, 40)}...' : _promptController.text}"',
                                    style: TextStyle(color: Colors.grey[400], fontSize: 13),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                ),
              ).animate().fade(duration: 500.ms).scale(begin: const Offset(0.95, 0.95)),
              const SizedBox(height: 12),
              if (aiState.generatedUrl != null && !aiState.isLoading)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _downloadImage(aiState.generatedUrl!),
                        icon: const Icon(Icons.download_rounded, size: 20),
                        label: const Text('Download'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryPurple,
                          side: const BorderSide(color: AppTheme.primaryPurple),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _promptController.clear();
                          ref.read(aiImageGenerationProvider.notifier).clearResult();
                          setState(() {
                            _showResult = false;
                            _selectedRatioIndex = 0;
                          });
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        label: const Text('New'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.grey,
                          side: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ).animate().fade(duration: 300.ms),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildModeTabs() {
    final currentMode = ref.watch(aiModeProvider);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildModeTab(
              icon: Icons.auto_awesome_rounded,
              label: 'Text to Image',
              isSelected: currentMode == AIMode.textToImage,
              onTap: () {
                ref.read(aiModeProvider.notifier).state = AIMode.textToImage;
                _removeImage();
              },
            ),
          ),
          Expanded(
            child: _buildModeTab(
              icon: Icons.image_rounded,
              label: 'Image to Image',
              isSelected: currentMode == AIMode.imageToImage,
              onTap: () {
                ref.read(aiModeProvider.notifier).state = AIMode.imageToImage;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTab({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(colors: [AppTheme.primaryPurple, AppTheme.primaryLight])
              : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: isSelected ? Colors.white : Colors.grey),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageUploader() {
    return GestureDetector(
      onTap: _pickImage,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: _uploadedImageBase64 != null ? 220 : 160,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _uploadedImageBase64 != null
                ? AppTheme.primaryPurple.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.1),
            width: _uploadedImageBase64 != null ? 2 : 1,
          ),
        ),
        child: _uploadedImageBase64 != null
            ? Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.memory(
                      base64Decode(_uploadedImageBase64!),
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: GestureDetector(
                      onTap: _removeImage,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _uploadedImageName ?? 'Image uploaded',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryPurple.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add_photo_alternate_rounded, size: 32, color: AppTheme.primaryPurple),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tap to upload your image',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'JPG, PNG up to 10MB',
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildStrengthSlider() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Transformation Strength',
                style: TextStyle(color: Colors.grey[400], fontSize: 13, fontWeight: FontWeight.w500),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primaryPurple.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${(_strength * 100).round()}%',
                  style: const TextStyle(color: AppTheme.primaryPurple, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppTheme.primaryPurple,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
              thumbColor: AppTheme.primaryPurple,
              overlayColor: AppTheme.primaryPurple.withValues(alpha: 0.1),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              trackHeight: 4,
            ),
            child: Slider(
              value: _strength,
              min: 0.1,
              max: 1.0,
              onChanged: (value) => setState(() => _strength = value),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Subtle',
                style: TextStyle(color: Colors.grey[500], fontSize: 11),
              ),
              Text(
                'Dramatic',
                style: TextStyle(color: Colors.grey[500], fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
