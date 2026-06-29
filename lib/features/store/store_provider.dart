import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../gallery/gallery_provider.dart';
import '../credits/credits_provider.dart';

final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  return CartNotifier(ref);
});

class CartState {
  final Set<String> selectedIds;

  CartState({this.selectedIds = const {}});

  int get totalItems => selectedIds.length;

  double get totalPrice => totalItems * 2.0;

  bool isSelected(String id) => selectedIds.contains(id);

  CartState copyWith({Set<String>? selectedIds}) {
    return CartState(selectedIds: selectedIds ?? this.selectedIds);
  }
}

class CartNotifier extends StateNotifier<CartState> {
  CartNotifier(this.ref) : super(CartState());

  final Ref ref;

  void toggle(String imageId) {
    final updated = Set<String>.from(state.selectedIds);
    if (updated.contains(imageId)) {
      updated.remove(imageId);
    } else {
      updated.add(imageId);
    }
    state = state.copyWith(selectedIds: updated);
  }

  void selectAll(Set<String> ids) {
    state = state.copyWith(selectedIds: ids);
  }

  void clearCart() {
    state = CartState();
  }
}

final checkoutProvider = FutureProvider.family<void, Set<String>>((ref, ids) async {
  if (ids.isEmpty) throw Exception('No items selected');

  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) throw Exception('Please login to checkout');

  final totalCredits = ids.length;

  final creditResponse = await Supabase.instance.client
      .from('credits')
      .select('balance')
      .eq('user_id', user.id)
      .maybeSingle();

  final balance = creditResponse?['balance'] as int? ?? 0;
  if (balance < totalCredits) {
    throw Exception('Insufficient credits. You need $totalCredits credits but have $balance.');
  }

  await Supabase.instance.client.rpc('deduct_credit', params: {
    'p_user_id': user.id,
    'p_cost': totalCredits,
  });

  ref.invalidate(imagesProvider);
  ref.invalidate(creditsProvider);
});
