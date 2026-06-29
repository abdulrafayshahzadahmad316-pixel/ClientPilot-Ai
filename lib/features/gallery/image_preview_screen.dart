import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import '../auth/auth_provider.dart';
import 'gallery_provider.dart';
import 'download_provider.dart';

class ImagePreviewScreen extends ConsumerWidget {
  final ImageModel image;
  const ImagePreviewScreen({super.key, required this.image});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadCountAsync = ref.watch(downloadLimitProvider);
    final downloadState = ref.watch(downloadActionProvider);

    ref.listen<AsyncValue<void>>(downloadActionProvider, (prev, next) {
      next.whenOrNull(
        error: (err, stack) {
          final message = err.toString().replaceAll('Exception: ', '');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message), 
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
          if (message.contains('already been claimed')) {
            Future.delayed(const Duration(milliseconds: 600), () {
              if (context.mounted) context.pop();
            });
          }
        },
        data: (_) {
          if (prev?.isLoading ?? false) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Image downloaded successfully!'), backgroundColor: Colors.green),
            );
            Future.delayed(const Duration(milliseconds: 600), () {
              if (context.mounted) context.pop();
            });
          }
        },
      );
    });

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Blurred Background for Premium Look
          Positioned.fill(
            child: CachedNetworkImage(
              imageUrl: image.thumbnailUrl ?? image.url,
              fit: BoxFit.cover,
              color: Colors.black.withValues(alpha: 0.6),
              colorBlendMode: BlendMode.darken,
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ColorFilter.mode(Colors.black.withValues(alpha: 0.3), BlendMode.darken),
              child: Container(color: Colors.transparent),
            ),
          ),

          // Main Image Preview (Clear & Large)
          Positioned.fill(
            bottom: 200, // Leave space for the card
            top: 50,
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 5.0,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6C3EF4).withValues(alpha: 0.3),
                          blurRadius: 30,
                          spreadRadius: -5,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Hero(
                      tag: image.id,
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: CachedNetworkImage(
                            imageUrl: image.url, // Original 4K
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Center(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: CachedNetworkImage(
                                      imageUrl: image.thumbnailUrl ?? image.url,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const CircularProgressIndicator(color: Color(0xFF6C3EF4)),
                                ],
                              ),
                            ),
                            errorWidget: (context, url, error) => const Icon(Icons.error, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          
          // Custom App Bar (Back Button)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 20,
            child: GestureDetector(
              onTap: () => context.pop(),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              ),
            ),
          ),

          // Bottom Info Card
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D0D1A).withValues(alpha: 0.7),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      image.title,
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      image.category,
                      style: TextStyle(color: Colors.grey[400], fontSize: 16, letterSpacing: 1.2),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    
                    // Download Status
                    downloadCountAsync.when(
                      data: (count) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: (count >= 10 ? Colors.redAccent : const Color(0xFFF4A83E)).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$count of 10 used today',
                          style: TextStyle(
                            color: count >= 10 ? Colors.redAccent : const Color(0xFFF4A83E), 
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      loading: () => const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      error: (_, _) => const SizedBox.shrink(),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Download Button
                    ElevatedButton.icon(
                      onPressed: downloadState.isLoading
                          ? null
                          : () {
                              final user = ref.read(authProvider).user;
                              if (user == null) {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    backgroundColor: const Color(0xFF1A1A2E),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    title: const Text('Login Required', style: TextStyle(color: Colors.white)),
                                    content: const Text('Please sign in to download images.', style: TextStyle(color: Colors.grey)),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                                      ),
                                      ElevatedButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                          context.push('/login?message=Login required to download');
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF6C3EF4),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                        child: const Text('Login'),
                                      ),
                                    ],
                                  ),
                                );
                                return;
                              }
                              ref.read(downloadActionProvider.notifier).downloadImage(image);
                            },
                      icon: downloadState.isLoading
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.download_for_offline_rounded),
                      label: const Text('DOWNLOAD ORIGINAL 4K', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6C3EF4),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 60),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
