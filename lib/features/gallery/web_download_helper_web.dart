// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'package:dio/dio.dart';

Future<void> triggerWebDownload(String url, String fileName) async {
  try {
    // 1. Fetch the original 4K bytes to ensure 100% quality
    final response = await Dio().get(
      url,
      options: Options(responseType: ResponseType.bytes),
    );

    // 2. Create a Blob from the raw bytes (identical copy)
    final blob = html.Blob([response.data]);
    
    // 3. Create a local URL for the blob
    final blobUrl = html.Url.createObjectUrlFromBlob(blob);
    
    // 4. Trigger the download using an anchor tag
    // Because the URL is local, the browser respects the "download" attribute
    // and saves it directly to the user's configured folder.
    html.AnchorElement(href: blobUrl)
      ..setAttribute("download", fileName)
      ..click();
    
    // 5. Revoke the URL to free browser memory
    html.Url.revokeObjectUrl(blobUrl);
  } catch (e) {
    // Fallback: If Blob fails, try standard link in a new tab as last resort
    html.AnchorElement(href: url)
      ..setAttribute("download", fileName)
      ..setAttribute("target", "_blank")
      ..click();
  }
}
