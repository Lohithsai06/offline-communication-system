import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

class MediaLoader {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: Duration(seconds: 10),
      receiveTimeout: Duration(seconds: 30),
    ),
  );

  /// Checks if a URL is reachable using HEAD request (3s timeout).
  static Future<bool> checkUrlReachable(String url) async {
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: Duration(seconds: 3),
          receiveTimeout: Duration(seconds: 3),
        ),
      );
      await dio.head(url);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Returns remote file size in bytes if available via HEAD response, otherwise null.
  static Future<int?> getRemoteFileSize(String url) async {
    try {
      final res = await _dio.head(url);
      final len = res.headers.value('content-length');
      if (len == null) return null;
      return int.tryParse(len);
    } catch (e) {
      return null;
    }
  }

  /// Downloads the file to the temporary directory and returns the local path.
  static Future<String> downloadToCache(
    String url, {
    Function(int, int)? onProgress,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final uri = Uri.parse(url);
    final filename = uri.pathSegments.isNotEmpty
        ? uri.pathSegments.last
        : 'file_${DateTime.now().millisecondsSinceEpoch}';
    final savePath = '${tempDir.path}/offline_comm_$filename';
    await _dio.download(
      url,
      savePath,
      onReceiveProgress: onProgress,
      options: Options(receiveTimeout: Duration.zero),
    );
    return savePath;
  }
}
