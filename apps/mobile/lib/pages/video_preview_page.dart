import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../services/file_download_service.dart';

class VideoPreviewPage extends StatefulWidget {
  final String url;
  const VideoPreviewPage({super.key, required this.url});

  static Route route(String url) =>
      MaterialPageRoute(builder: (_) => VideoPreviewPage(url: url));

  @override
  State<VideoPreviewPage> createState() => _VideoPreviewPageState();
}

class _VideoPreviewPageState extends State<VideoPreviewPage> {
  VideoPlayerController? _controller;
  ChewieController? _chewieController;
  bool _initializing = true;
  String? _errorMsg;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _initController() async {
    try {
      debugPrint('🎥 Loading video: ${widget.url}');

      // Validate URL
      if (widget.url.isEmpty) {
        throw Exception('Video URL is empty');
      }

      _controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        httpHeaders: {
          'Accept': 'video/mp4,video/*',
          'Cache-Control': 'no-cache',
        },
      );

      debugPrint('⏳ Initializing video controller...');
      await _controller!.initialize().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Video initialization timeout after 30 seconds');
        },
      );
      debugPrint('✅ Video initialized successfully');

      if (!mounted) return;

      _chewieController = ChewieController(
        videoPlayerController: _controller!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        allowPlaybackSpeedChanging: true,
        errorBuilder: (context, errorMessage) {
          debugPrint('❌ Video player error: $errorMessage');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.white54,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Failed to load video',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    errorMessage,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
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
          );
        },
      );

      if (!mounted) return;
      setState(() {
        _initializing = false;
      });
    } catch (e) {
      debugPrint('❌ Video initialization error: $e');
      if (!mounted) return;
      setState(() {
        _errorMsg = 'Failed to load video: $e';
        _initializing = false;
      });
    }
  }

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);

    try {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Downloading video...')));

      final saved = await FileDownloadService.saveFromUrl(
        widget.url,
        isVideo: true,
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
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: _downloading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.download),
            onPressed: _downloading ? null : _download,
          ),
        ],
      ),
      body: Center(
        child: _initializing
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
            : _errorMsg != null
            ? Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.white54,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Failed to load video',
                      style: TextStyle(color: Colors.white70, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMsg!,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.url,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _download,
                      icon: const Icon(Icons.download),
                      label: const Text('Download Video'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white24,
                      ),
                    ),
                  ],
                ),
              )
            : _chewieController != null
            ? Chewie(controller: _chewieController!)
            : const Center(
                child: Text(
                  'Unable to play video',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
      ),
    );
  }
}
