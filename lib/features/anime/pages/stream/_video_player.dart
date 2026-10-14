import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';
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
  StreamSubscription<bool>? _bufferingSubscription;
  StreamSubscription<String>? _errorSubscription;

  bool _isBuffering = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = Player();
    _controller = VideoController(_player);

    _bufferingSubscription = _player.stream.buffering.listen((buffering) {
      if (!mounted) return;
      setState(() => _isBuffering = buffering);
    });
    _errorSubscription = _player.stream.error.listen((message) {
      if (!mounted) return;
      setState(() {
        _error = message;
        _isBuffering = false;
      });
    });
    _openStream();
  }

  @override
  void didUpdateWidget(covariant AnimeVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stream.url != widget.stream.url ||
        oldWidget.stream.headers != widget.stream.headers) {
      _openStream();
    }
  }

  Future<void> _openStream() async {
    if (!mounted) return;
    setState(() {
      _isBuffering = true;
      _error = null;
    });

    try {
      await _player.open(
        Media(widget.stream.url, httpHeaders: widget.stream.headers),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isBuffering = false;
      });
    }
  }

  @override
  void dispose() {
    _bufferingSubscription?.cancel();
    _errorSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _buildMessage(
        'Gagal memutar video. Periksa server atau coba server lain.',
      );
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

  Widget _buildMessage(String message) => AspectRatio(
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
