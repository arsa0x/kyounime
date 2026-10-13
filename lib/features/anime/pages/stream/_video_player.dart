import 'package:flutter/material.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class AnimeVideoPlayer extends StatefulWidget {
  const AnimeVideoPlayer({super.key, required this.stream});

  final ResolvedAnimeStreamModel stream;

  @override
  State<AnimeVideoPlayer> createState() => _AnimeVideoPlayerState();
}

class _AnimeVideoPlayerState extends State<AnimeVideoPlayer> {
  late final Player _player;
  late final VideoController _controller;

  bool _isBuffering = true;
  String? _error;

  @override
  void initState() {
    super.initState();

    _player = Player();
    _controller = VideoController(_player);

    _openStream();
  }

  Future<void> _openStream() async {
    try {
      await _player.open(
        Media(widget.stream.url, httpHeaders: widget.stream.headers),
      );

      if (mounted) {
        setState(() {
          _isBuffering = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _isBuffering = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _buildMessage('Gagal memutar video ${widget.stream.url}: $_error');
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Video(controller: _controller, controls: MaterialVideoControls),

          if (_isBuffering)
            const ColoredBox(
              color: Colors.black54,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildMessage(String message) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
