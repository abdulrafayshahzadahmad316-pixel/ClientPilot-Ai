import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_theme.dart';
import '../../core/config.dart';
import '../../core/error_boundary.dart';
import '../auth/auth_provider.dart';
import '../gallery/gallery_provider.dart';
import '../credits/credits_provider.dart';
import 'store_provider.dart';

class StoreScreen extends ConsumerWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(imagesRealtimeProvider);
    final selectedCategory = ref.watch(categoryProvider);
    final searchQuery = ref.watch(searchProvider);
    final imagesAsync = ref.watch(imagesProvider(selectedCategory));
    final cartState = ref.watch(cartProvider);
    final creditsAsync = ref.watch(creditsProvider);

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
              child: const Icon(Icons.store_rounded, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 10),
            const Text('Assets Store', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 22)),
          ],
        ),
        actions: [
          creditsAsync.when(
            data: (credits) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => context.push('/credits'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppTheme.accentGold, Color(0xFFD4890F)]),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.monetization_on_rounded, size: 14, color: Colors.black),
                      const SizedBox(width: 4),
                      Text('${credits.balance}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          ref.watch(authProvider).user == null
              ? TextButton.icon(
                  onPressed: () => context.push('/login'),
                  icon: const Icon(Icons.login, color: AppTheme.accentGold, size: 18),
                  label: const Text('Login', style: TextStyle(color: AppTheme.accentGold, fontSize: 13)),
                )
              : const SizedBox.shrink(),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: TextField(
              onChanged: (val) => ref.read(searchProvider.notifier).state = val,
              decoration: InputDecoration(
                hintText: 'Search premium assets...',
                prefixIcon: const Icon(Icons.search, color: AppTheme.primaryPurple),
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
                        Icon(Icons.store_mall_directory_outlined, size: 72, color: Colors.grey[800]),
                        const SizedBox(height: 20),
                        Text(
                          images.isEmpty ? 'No assets available yet.' : 'No assets match your search.',
                          style: TextStyle(color: Colors.grey[500], fontSize: 16),
                        ),
                      ],
                    ),
                  );
                }

                return NotificationListener<ScrollNotification>(
                  onNotification: (scrollInfo) {
                    if (scrollInfo is ScrollEndNotification && scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 200) {
                    }
                    return false;
                  },
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 280,
                      childAspectRatio: 16 / 19,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final image = filtered[index];
                      final isSelected = ref.watch(cartProvider).isSelected(image.id);
                      return _AssetCard(
                        image: image,
                        isSelected: isSelected,
                      ).animate().fade(duration: 300.ms, delay: (index * 40).ms).slideY(begin: 0.08);
                    },
                  ),
                );
              },
              loading: () => _ShimmerGrid(),
              error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.redAccent))),
            ),
          ),
        ],
      ),
      bottomSheet: cartState.totalItems > 0
          ? _FloatingCheckoutBar(cartState: cartState)
          : null,
    );
  }
}

class _ShimmerGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 280,
        childAspectRatio: 16 / 19,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: 6,
      itemBuilder: (_, i) => Container(
        decoration: AppTheme.glassmorphism(radius: 20, opacity: 0.04),
        child: Column(
          children: [
            Expanded(
              flex: 3,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 12, width: 100, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(6))),
                    const SizedBox(height: 8),
                    Container(height: 10, width: 60, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(6))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ).animate(onPlay: (c) => c.repeat(reverse: true)).shimmer(duration: 1200.ms, color: Colors.white.withValues(alpha: 0.04)),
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
              label: Text(cat, style: TextStyle(fontSize: 13, color: isSelected ? Colors.white : Colors.grey)),
              selected: isSelected,
              onSelected: (_) => ref.read(categoryProvider.notifier).state = cat,
              selectedColor: AppTheme.primaryPurple,
              backgroundColor: Colors.white.withValues(alpha: 0.04),
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
          );
        },
      ),
    );
  }
}

class _AssetCard extends ConsumerWidget {
  final dynamic image;
  final bool isSelected;

  const _AssetCard({required this.image, required this.isSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => ref.read(cartProvider.notifier).toggle(image.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.primaryPurple : Colors.white.withValues(alpha: 0.06),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: AppTheme.primaryPurple.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 4))]
              : [],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Container(
            color: isSelected ? AppTheme.primaryPurple.withValues(alpha: 0.08) : AppTheme.bgCard,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(image.thumbnailUrl ?? image.url, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppTheme.bgCard,
                          child: const Icon(Icons.broken_image_rounded, color: Colors.grey, size: 32),
                        ),
                        loadingBuilder: (_, child, progress) => progress == null ? child : Container(
                          color: AppTheme.bgCard,
                          child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? AppTheme.primaryPurple : Colors.black.withValues(alpha: 0.5),
                            border: Border.all(color: isSelected ? AppTheme.primaryPurple : Colors.white.withValues(alpha: 0.4), width: 2),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                              : null,
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 24, 12, 10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.7)],
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.currency_rupee_rounded, size: 14, color: AppTheme.accentGold),
                              const SizedBox(width: 2),
                              Text(
                                '${AppConfig.pricePerImage.toInt()}',
                                style: const TextStyle(color: AppTheme.accentGold, fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          image.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(image.category, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingCheckoutBar extends ConsumerWidget {
  final CartState cartState;

  const _FloatingCheckoutBar({required this.cartState});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 16,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.bgCard.withValues(alpha: 0.95),
            AppTheme.bgDark.withValues(alpha: 0.98),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(top: BorderSide(color: AppTheme.primaryPurple.withValues(alpha: 0.2))),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryPurple.withValues(alpha: 0.15),
            blurRadius: 30,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primaryPurple.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.shopping_bag_rounded, color: AppTheme.primaryPurple, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cartState.totalItems} asset${cartState.totalItems > 1 ? 's' : ''} selected',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
                ),
                Text(
                  '${AppConfig.currencySymbol}${cartState.totalPrice.toInt()} total',
                  style: const TextStyle(color: AppTheme.accentGold, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => _showCheckoutSheet(context, ref),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
              shadowColor: AppTheme.primaryPurple.withValues(alpha: 0.4),
            ),
            child: const Text('Checkout', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ],
      ),
    );
  }

  void _showCheckoutSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _CheckoutSheet(itemCount: cartState.totalItems, totalPrice: cartState.totalPrice),
    );
  }
}

class _CheckoutSheet extends ConsumerWidget {
  final int itemCount;
  final double totalPrice;

  const _CheckoutSheet({required this.itemCount, required this.totalPrice});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 20, 28, 32),
      decoration: const BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Order Summary', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.glassmorphism(radius: 16, opacity: 0.06),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Assets', style: TextStyle(color: Colors.grey[300], fontSize: 15)),
                    Text('$itemCount', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Price per asset', style: TextStyle(color: Colors.grey[300], fontSize: 15)),
                    Text('${AppConfig.currencySymbol}${AppConfig.pricePerImage.toInt()}', style: TextStyle(color: Colors.grey[300], fontSize: 15)),
                  ],
                ),
                const Divider(color: AppTheme.borderWhite, height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    Text(
                      '${AppConfig.currencySymbol}${totalPrice.toInt()}',
                      style: const TextStyle(color: AppTheme.accentGold, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () async {
              try {
                ref.read(cartProvider.notifier).clearCart();
                if (context.mounted) {
                  Navigator.pop(context);
                  showSuccessToast(context, 'Order placed! Your assets are ready.');
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.pop(context);
                  showErrorToast(context, e.toString().replaceAll('Exception: ', ''));
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              shadowColor: AppTheme.primaryPurple.withValues(alpha: 0.4),
            ),
            child: const Text('Place Order', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
