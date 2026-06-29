import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/auth_provider.dart';

class ImageModel {
  final String id;
  final String title;
  final String url;
  final String? thumbnailUrl;
  final String category;
  final bool isDownloaded;

  ImageModel({
    required this.id,
    required this.title,
    required this.url,
    this.thumbnailUrl,
    required this.category,
    this.isDownloaded = false,
  });

  factory ImageModel.fromJson(Map<String, dynamic> json) {
    return ImageModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      url: json['url'] as String? ?? '',
      thumbnailUrl: json['thumbnail_url'] as String?,
      category: json['category'] as String? ?? '',
      isDownloaded: json['is_downloaded'] as bool? ?? false,
    );
  }
}

final imagesProvider = FutureProvider.family<List<ImageModel>, String?>((ref, category) async {
  ref.watch(authProvider);
  try {
    var query = Supabase.instance.client
        .from('images')
        .select()
        .eq('is_downloaded', false);
    
    if (category != null && category != 'All') {
      query = query.eq('category', category);
    }
    
    final response = await query.order('created_at', ascending: false);
    return (response as List).map((e) => ImageModel.fromJson(e)).toList();
  } catch (e) {
    debugPrint('Gallery fetch error (may be RLS for guest): $e');
    return [];
  }
});

/// Invalidate imagesProvider when any row changes via realtime.
/// Users must enable Realtime for the `images` table in Supabase Dashboard.
final imagesRealtimeProvider = Provider<StreamSubscription?>((ref) {
  RealtimeChannel? channel;
  try {
    channel = Supabase.instance.client
        .channel('images-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          table: 'images',
          callback: (_) {
            // Invalidate ALL cached category queries
            ref.invalidate(imagesProvider);
          },
        )
        .subscribe();
  } catch (_) {}

  ref.onDispose(() => channel?.unsubscribe());
  return null;
});

final searchProvider = StateProvider<String>((ref) => '');
final categoryProvider = StateProvider<String>((ref) => 'All');
