import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../services/file_download_service.dart';

class FilePreviewPage extends StatefulWidget {
  final String url;
  final String filename;
  final String? mimeType;
  const FilePreviewPage({
    super.key,
    required this.url,
    required this.filename,
    this.mimeType,
  });

  static Route route(String url, String filename, {String? mimeType}) =>
      MaterialPageRoute(
        builder: (_) =>
            FilePreviewPage(url: url, filename: filename, mimeType: mimeType),
      );

  @override
  State<FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends State<FilePreviewPage> {
  bool _downloading = false;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _isVideo = false;
  bool _isImage = false;
  bool _videoInitializing = false;
  String? _videoError;

  @override
  void initState() {
    super.initState();
    // Validate URL
    debugPrint('📂 FilePreviewPage opened for: ${widget.filename}');
    debugPrint('🔗 URL: ${widget.url}');
    if (widget.url.isEmpty) {
      debugPrint('❌ ERROR: File URL is empty!');
    } else if (widget.url.contains('localhost') ||
        widget.url.contains('127.0.0.1')) {
      debugPrint('⚠️ WARNING: URL uses localhost - will fail on mobile!');
    } else if (widget.url.contains('http://http://') ||
        widget.url.contains('https://https://')) {
      debugPrint('❌ ERROR: URL has double protocol!');
    } else {
      debugPrint('✅ URL format valid');
    }
    _detectFileType();
  }

  void _detectFileType() {
    final lower = widget.filename.toLowerCase();
    final mime = widget.mimeType?.toLowerCase();

    // Check if it's an image
    if ((mime != null && mime.startsWith('image/')) ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp')) {
      setState(() => _isImage = true);
      return;
    }

    // Check if it's a video
    if ((mime != null && mime.startsWith('video/')) ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv')) {
      setState(() {
        _isVideo = true;
        _videoInitializing = true;
      });
      _initVideoPlayer();
      return;
    }
  }

  Future<void> _initVideoPlayer() async {
    try {
      debugPrint('🎥 Initializing video player for: ${widget.url}');
      _videoController = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        httpHeaders: {'Accept': 'video/*', 'Range': 'bytes=0-'},
      );
      await _videoController!.initialize();
      debugPrint('✅ Video initialized successfully');

      _chewieController = ChewieController(
        videoPlayerController: _videoController!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Colors.white54,
                ),
                const SizedBox(height: 16),
                Text(
                  'Failed to load video',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      );

      if (!mounted) return;
      setState(() {
        _videoInitializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _videoError = 'Failed to load video: $e';
        _videoInitializing = false;
      });
    }
  }

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);

    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Downloading...')));

      final saved = await FileDownloadService.saveFromUrl(
        widget.url,
        isVideo: _isVideo,
      );

      if (!mounted) return;
      if (saved != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Saved to: $saved')));
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Download failed')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _isImage || _isVideo ? Colors.black : null,
      appBar: AppBar(
        backgroundColor: _isImage || _isVideo ? Colors.black : null,
        elevation: 0,
        iconTheme: _isImage || _isVideo
            ? const IconThemeData(color: Colors.white)
            : null,
        title: Text(
          widget.filename,
          style: _isImage || _isVideo
              ? const TextStyle(color: Colors.white)
              : null,
        ),
        actions: [
          IconButton(
            icon: _downloading
                ? SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _isImage || _isVideo
                            ? Colors.white
                            : Theme.of(context).primaryColor,
                      ),
                    ),
                  )
                : const Icon(Icons.download),
            onPressed: _downloading ? null : _download,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    // Image preview
    if (_isImage) {
      return PhotoView(
        imageProvider: CachedNetworkImageProvider(
          widget.url,
          headers: {'Accept': 'image/*', 'Cache-Control': 'no-cache'},
        ),
        loadingBuilder: (context, event) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: Colors.white),
              const SizedBox(height: 16),
              Text('Loading image...', style: TextStyle(color: Colors.white70)),
              if (event != null && event.expectedTotalBytes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${(event.cumulativeBytesLoaded / 1024).toStringAsFixed(0)} / ${(event.expectedTotalBytes! / 1024).toStringAsFixed(0)} KB',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        errorBuilder: (context, error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.broken_image, size: 64, color: Colors.white54),
                const SizedBox(height: 16),
                Text(
                  'Failed to load image',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'Error: ${error.toString()}',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.url,
                  style: TextStyle(color: Colors.white38, fontSize: 10),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _download,
                  icon: const Icon(Icons.download),
                  label: const Text('Download Instead'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white24,
                  ),
                ),
              ],
            ),
          ),
        ),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 3,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        enableRotation: true,
      );
    }

    // Video preview
    if (_isVideo) {
      return Center(
        child: _videoInitializing
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text(
                    'Loading video...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              )
            : _videoError != null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.white54,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _videoError!,
                    style: TextStyle(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.url,
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              )
            : _chewieController != null
                ? Chewie(controller: _chewieController!)
                : const Center(
                    child: Text(
                      'Unable to play video',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
      );
    }

    // Generic file (no preview)
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.insert_drive_file, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            widget.filename,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _downloading ? null : _download,
            icon: _downloading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download),
            label: Text(_downloading ? 'Downloading...' : 'Download File'),
          ),
          const SizedBox(height: 16),
          const Expanded(
            child: Center(
              child: Text(
                'Preview not available for this file type',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
