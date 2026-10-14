import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class SelectedSourceNotifier extends Notifier<VideoSourceModel?> {
  @override
  VideoSourceModel? build() => null;

  void select(VideoSourceModel source) {
    state = source;
  }
}

final selectedSourceProvider =
    NotifierProvider<SelectedSourceNotifier, VideoSourceModel?>(
      () => SelectedSourceNotifier(),
    );

class SelectMirror extends StatefulWidget {
  const SelectMirror({
    super.key,
    required this.sources,
    required this.onSelected,
    this.initialSource,
  });

  final List<VideoSourceModel> sources;
  final VideoSourceModel? initialSource;
  final ValueChanged<VideoSourceModel> onSelected;

  @override
  State<SelectMirror> createState() => _SelectMirrorState();
}

class _SelectMirrorState extends State<SelectMirror> {
  VideoSourceModel? _selected;

  Map<VideoQuality, List<VideoSourceModel>> get _grouped {
    final result = <VideoQuality, List<VideoSourceModel>>{};

    for (final source in widget.sources) {
      result.putIfAbsent(source.quality, () => []).add(source);
    }

    return result;
  }

  VideoQuality get _quality => _selected?.quality ?? VideoQuality.unknown;

  List<VideoSourceModel> get _qualitySources => _grouped[_quality] ?? [];

  @override
  void initState() {
    super.initState();
    _syncSelection(notify: true);
  }

  @override
  void didUpdateWidget(covariant SelectMirror oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.sources != widget.sources ||
        oldWidget.initialSource != widget.initialSource) {
      _syncSelection(notify: true);
    }
  }

  void _syncSelection({required bool notify}) {
    final sources = widget.sources;

    if (sources.isEmpty) {
      _selected = null;
      return;
    }

    final preferred = widget.initialSource ?? _selected;

    _selected = sources.cast<VideoSourceModel?>().firstWhere(
      (source) => source == preferred,
      orElse: () => sources.first,
    );

    if (notify) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selected != null) {
          widget.onSelected(_selected!);
        }
      });
    }
  }

  void _selectQuality(String? quality) {
    if (quality == null) return;

    final options = _grouped[quality];
    if (options == null || options.isEmpty) return;

    final currentServer = _selected?.server;
    final next = options.cast<VideoSourceModel?>().firstWhere(
      (source) => source?.server == currentServer,
      orElse: () => options.first,
    );

    setState(() => _selected = next);
    widget.onSelected(next!);
  }

  void _selectServer(String? server) {
    if (server == null) return;

    final next = _qualitySources.firstWhere(
      (source) => source.server == server,
    );

    setState(() => _selected = next);
    widget.onSelected(next);
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _grouped;

    if (widget.sources.isEmpty) {
      return const SizedBox.shrink();
    }

    final qualities = grouped.keys.toList();
    final servers = _qualitySources
        .map((source) => source.server)
        .toSet()
        .toList();

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('quality-$_quality'),
            initialValue: _quality.name,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Kualitas',
              prefixIcon: Icon(Icons.high_quality_outlined),
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: qualities.map((quality) {
              return DropdownMenuItem(
                value: quality.name,
                child: Text(quality.name),
              );
            }).toList(),
            onChanged: _selectQuality,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('server-${_selected?.server}'),
            initialValue: _selected?.server,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Server',
              prefixIcon: Icon(Icons.dns_outlined),
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: servers.map((server) {
              return DropdownMenuItem(
                value: server,
                child: Text(
                  server ?? "unknown",
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: _selectServer,
          ),
        ),
      ],
    );
  }
}
