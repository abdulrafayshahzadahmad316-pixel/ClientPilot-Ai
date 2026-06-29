import 'dart:io';
import 'package:dio/dio.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/auth_provider.dart';
import 'gallery_provider.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;

import 'web_download_helper.dart' if (dart.library.html) 'web_download_helper_web.dart';

final downloadLimitProvider = FutureProvider<int>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) return 0;

  final now = DateTime.now().toUtc();
  final todayStart = DateTime.utc(now.year, now.month, now.day).toIso8601String();

  final response = await Supabase.instance.client
      .from('downloads')
      .select('id')
      .eq('user_id', userId)
      .gte('downloaded_at', todayStart);

  return (response as List).length;
});

class DownloadNotifier extends StateNotifier<AsyncValue<void>> {
  DownloadNotifier(this.ref) : super(const AsyncValue.data(null));
  final Ref ref;

  Future<void> downloadImage(ImageModel image) async {
    state = const AsyncValue.loading();
    try {
      final user = ref.read(authProvider).user;
      if (user == null) throw Exception('User not logged in');

      final isAdmin = await ref.read(isAdminProvider.future);

      if (!isAdmin) {
        // 1. Check Daily Limit (client-side UX, race-condition-safe via RPC)
        final currentCount = await ref.read(downloadLimitProvider.future);
        if (currentCount >= 10) {
          throw Exception('Daily download limit (10) reached. Come back tomorrow for more!');
        }

        // 2. Atomic Claim via RPC (FOR UPDATE lock prevents concurrent claims)
        final response = await Supabase.instance.client.rpc('claim_image', params: {
          'p_image_id': image.id,
          'p_user_id': user.id,
        });

        final result = (response as List).first;
        if (result['success'] == false) {
          throw Exception(result['message']);
        }
      } else {
        // Admin: record download without claiming (image stays visible)
        await Supabase.instance.client.from('downloads').insert({
          'user_id': user.id,
          'image_id': image.id,
          'downloaded_at': DateTime.now().toUtc().toIso8601String(),
        });
      }

      final cleanFileName = '${image.title.replaceAll(RegExp(r'[^\w\s-]'), '')}.jpg';

      if (kIsWeb) {
        // Trigger automatic web download using anchor tag
        await triggerWebDownload(image.url, cleanFileName);
      } else {
        // Download the image using Dio for mobile
        final tempDir = await getTemporaryDirectory();
        final ext = image.url.split('.').last.split('?').first;
        final fileExtension = ext.isNotEmpty && ext.length <= 4 ? ext : 'jpg';
        final savePath = '${tempDir.path}/${image.id}.$fileExtension';
        
        await Dio().download(image.url, savePath);

        // Save to gallery
        final hasAccess = await Gal.requestAccess();
        if (hasAccess) {
          await Gal.putImage(savePath);
        } else {
          throw Exception('Storage permission denied.');
        }

        // Clean up temp file
        try {
          final file = File(savePath);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
      }

      // 4. Delete from Supabase Storage ONLY for non-admins (Exclusive claim)
      if (!isAdmin) {
        try {
          final uri = Uri.parse(image.url);
          final fileName = uri.pathSegments.last;
          await Supabase.instance.client.storage.from('gallery').remove([fileName]);
        } catch (e) {
          debugPrint('Storage cleanup failed: $e');
        }
      }

      // Refresh providers
      ref.invalidate(downloadLimitProvider);
      ref.invalidate(imagesProvider);

      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final downloadActionProvider = StateNotifierProvider<DownloadNotifier, AsyncValue<void>>((ref) {
  return DownloadNotifier(ref);
});
