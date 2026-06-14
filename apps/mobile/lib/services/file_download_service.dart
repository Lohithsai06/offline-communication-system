import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as path_helper;

class FileDownloadService {
  /// Downloads the remote file and saves to Android gallery folders.
  /// Images → /storage/emulated/0/Pictures/OfflineChat/
  /// Videos → /storage/emulated/0/Movies/OfflineChat/
  /// Others → /storage/emulated/0/Download/OfflineChat/
  /// Returns the saved local path on success, or null on failure.
  static Future<String?> saveFromUrl(String url, {bool isVideo = false}) async {
    try {
      debugPrint('📥 Starting download from: $url');

      // Get filename from URL
      final fileName = Uri.parse(url).pathSegments.last.split('?').first;
      final extension = path_helper.extension(fileName).toLowerCase();

      // Detect file category
      bool isImage = [
        '.png',
        '.jpg',
        '.jpeg',
        '.gif',
        '.webp',
        '.bmp',
      ].contains(extension);
      bool isVideoFile =
          isVideo ||
          ['.mp4', '.mov', '.webm', '.avi', '.mkv'].contains(extension);

      // Request storage permission
      if (Platform.isAndroid) {
        PermissionStatus status;

        // For Android 13+ (API 33+), use granular permissions
        if (await Permission.photos.isRestricted == false) {
          if (isImage) {
            status = await Permission.photos.request();
          } else if (isVideoFile) {
            status = await Permission.videos.request();
          } else {
            status = await Permission.storage.request();
          }
        } else {
          // Android 10-12
          status = await Permission.storage.request();
        }

        if (!status.isGranted) {
          debugPrint('⚠️ Storage permission denied');
          // Continue anyway, will use cache fallback
        }
      }

      String? savePath;

      // Try to save to appropriate gallery folder on Android
      if (Platform.isAndroid) {
        try {
          String targetDir;
          if (isImage) {
            targetDir = '/storage/emulated/0/Pictures/OfflineChat';
          } else if (isVideoFile) {
            targetDir = '/storage/emulated/0/Movies/OfflineChat';
          } else {
            targetDir = '/storage/emulated/0/Download/OfflineChat';
          }

          final dir = Directory(targetDir);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
            debugPrint('✅ Created directory: $targetDir');
          }

          savePath = '$targetDir/$fileName';

          // Download using Dio for better control
          final dio = Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(minutes: 5),
              headers: {'Accept': '*/*'},
            ),
          );

          await dio.download(
            url,
            savePath,
            onReceiveProgress: (received, total) {
              if (total != -1) {
                final progress = (received / total * 100).toStringAsFixed(0);
                debugPrint('📊 Download progress: $progress%');
              }
            },
          );

          debugPrint('✅ File saved to gallery: $savePath');

          // Trigger media scan so it appears in gallery apps
          if (isImage || isVideoFile) {
            try {
              // Note: MediaScanner requires additional setup via platform channel
              // For now, the file is accessible even without scanning
              debugPrint('💡 File saved and accessible at: $savePath');
            } catch (e) {
              debugPrint('Media scan skipped: $e');
            }
          }

          return savePath;
        } catch (e) {
          debugPrint('❌ Failed to save to gallery: $e');
          // Continue to fallback
        }
      }

      // Fallback: save to app cache directory
      try {
        final cacheDir = await getTemporaryDirectory();
        savePath = '${cacheDir.path}/$fileName';

        final dio = Dio();
        await dio.download(url, savePath);

        debugPrint('✅ File saved to cache: $savePath');
        return savePath;
      } catch (e) {
        debugPrint('❌ Cache download failed: $e');
        return null;
      }
    } catch (e) {
      debugPrint('❌ FileDownloadService error: $e');
      return null;
    }
  }

  /// Fallback: open the given URL in external browser for user to download
  static Future<void> openUrlInBrowser(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw 'Could not open $url';
    }
  }
}
