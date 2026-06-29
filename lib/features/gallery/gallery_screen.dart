import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_theme.dart';
import 'gallery_provider.dart';
import '../auth/auth_provider.dart';

class GalleryScreen extends ConsumerWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(imagesRealtimeProvider);
    final selectedCategory = ref.watch(categoryProvider);
    final searchQuery = ref.watch(searchProvider);
    final imagesAsync = ref.watch(imagesProvider(selectedCategory));
    final isAdminAsync = ref.watch(isAdminProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppTheme.primaryPurple, AppTheme.primaryLight]),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(color: AppTheme.primaryPurple.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
                ],
              ),
              child: const Icon(Icons.auto_awesome, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Text('Audopix', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.4, fontSize: 22, color: Colors.white.withValues(alpha: 0.95))),
          ],
        ),
        actions: [
          isAdminAsync.when(
            data: (isAdmin) => isAdmin
                ? IconButton(
                    icon: const Icon(Icons.admin_panel_settings, color: AppTheme.accentGold),
                    onPressed: () => context.push('/admin'),
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          ref.watch(authProvider).user != null
              ? IconButton(
                  icon: const Icon(Icons.logout, color: Colors.grey),
                  onPressed: () async {
                    await ref.read(authProvider.notifier).signOut();
                    if (context.mounted) context.go('/');
                  },
                )
              : Container(
                  margin: const EdgeInsets.only(right: 8),
                  child: TextButton(
                    onPressed: () => context.push('/login'),
                    style: TextButton.styleFrom(
                      backgroundColor: AppTheme.primaryPurple.withValues(alpha: 0.15),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.login_rounded, color: AppTheme.primaryPurple, size: 16),
                        SizedBox(width: 6),
                        Text('Login', style: TextStyle(color: AppTheme.primaryPurple, fontWeight: FontWeight.w600, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: MeshGradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: TextField(
                  onChanged: (val) => ref.read(searchProvider.notifier).state = val,
                  decoration: InputDecoration(
                    hintText: 'Search premium images...',
                    prefixIcon: const Icon(Icons.search, color: AppTheme.primaryPurple, size: 20),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _CategoryFilters(),
              const SizedBox(height: 8),
              Expanded(
                child: imagesAsync.when(
                  data: (images) {
                    final filtered = images.where((img) =>
                      img.title.toLowerCase().contains(searchQuery.toLowerCase())).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.image_not_supported_outlined, size: 72, color: Colors.grey[800]),
                            const SizedBox(height: 20),
                            Text(
                              images.isEmpty ? 'No images available yet.' : 'No images match your search.',
                              style: TextStyle(color: Colors.grey[500], fontSize: 16),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Browse the Asset Store for premium content',
                              style: TextStyle(color: Colors.grey[700], fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    }

                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 320,
                        childAspectRatio: 16 / 10,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final image = filtered[index];
                        return _ImageCard(image: image).animate().fade(duration: 350.ms, delay: (index * 60).ms).slideY(begin: 0.08, curve: Curves.easeOutQuint);
                      },
                    );
                  },
                  loading: () => GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 320,
                      childAspectRatio: 16 / 10,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: 6,
                    itemBuilder: (_, i) => const _ShimmerCard(),
                  ),
                  error: (err, _) => Center(
                    child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryFilters extends ConsumerWidget {
  final categories = ['All', 'Nature', 'Architecture', 'Abstract', 'People', 'Technology'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(categoryProvider);

    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selected == cat;
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ChoiceChip(
              label: Text(cat, style: TextStyle(fontSize: 13, color: isSelected ? Colors.white : Colors.grey, fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal)),
              selected: isSelected,
              onSelected: (_) => ref.read(categoryProvider.notifier).state = cat,
              selectedColor: AppTheme.primaryPurple,
              backgroundColor: Colors.white.withValues(alpha: 0.04),
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            ),
          );
        },
      ),
    );
  }
}

class _ShimmerCard extends StatelessWidget {
  const _ShimmerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 12, width: 120,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(6)),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 10, width: 70,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(6)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate(onPlay: (c) => c.repeat(reverse: true)).shimmer(duration: 1400.ms, color: Colors.white.withValues(alpha: 0.05));
  }
}

class _ImageCard extends StatefulWidget {
  final dynamic image;
  const _ImageCard({required this.image});

  @override
  State<_ImageCard> createState() => _ImageCardState();
}

class _ImageCardState extends State<_ImageCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: () => context.push('/preview', extra: widget.image),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutQuint,
          transform: Matrix4.identity()..scale(_isHovered ? 1.03 : 1.0),
          transformAlignment: Alignment.center,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _isHovered ? AppTheme.primaryPurple.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.06),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryPurple.withValues(alpha: _isHovered ? 0.25 : 0.08),
                  blurRadius: _isHovered ? 24 : 12,
                  offset: Offset(0, _isHovered ? 8 : 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: widget.image.thumbnailUrl ?? widget.image.url,
                    fit: BoxFit.cover,
                    memCacheWidth: 400,
                    maxWidthDiskCache: 600,
                    placeholder: (_, __) => Container(
                      color: AppTheme.bgCard,
                      child: const Center(
                        child: SizedBox(
                          width: 24, height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryPurple),
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      color: AppTheme.bgCard,
                      child: const Icon(Icons.broken_image_rounded, color: Colors.grey, size: 32),
                    ),
                  ),
                  Positioned(
                    bottom: 0, left: 0, right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.8)],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.image.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white,
                              shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryPurple.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  widget.image.category,
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 10, fontWeight: FontWeight.w500),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.favorite_border_rounded, size: 14, color: Colors.white70),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isHovered)
                    Positioned(
                      top: 12, right: 12,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                        ),
                        child: const Icon(Icons.visibility_rounded, size: 18, color: Colors.white),
                      ).animate().fade(duration: 200.ms).scale(begin: const Offset(0.7, 0.7)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
