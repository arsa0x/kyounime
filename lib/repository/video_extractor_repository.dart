import 'package:kyounime/content/domain/contracts/video_extractor.dart';
import 'package:kyounime/content/domain/models/video_reference.dart';
import 'package:kyounime/core/exception.dart';

class VideoExtractorRegistry {
  final List<VideoExtractor> _extractors;

  late final Map<String, List<VideoExtractor>> _byDomain = _buildDomainIndex();

  VideoExtractorRegistry(Iterable<VideoExtractor> extractors)
    : _extractors = List.unmodifiable(
        [...extractors]..sort((a, b) => b.priority.compareTo(a.priority)),
      );

  static String _normalizeDomain(String value) {
    return value.toLowerCase().trim().replaceFirst(RegExp(r'^www\.'), '');
  }

  Map<String, List<VideoExtractor>> _buildDomainIndex() {
    final map = <String, List<VideoExtractor>>{};
    for (final extractor in _extractors) {
      for (final domain in extractor.domains) {
        final normalized = _normalizeDomain(domain);

        map.putIfAbsent(normalized, () => []).add(extractor);
      }
    }
    return map;
  }

  Iterable<VideoExtractor> candidates(VideoReference reference) sync* {
    final host = _normalizeDomain(reference.url.host);
    final indexed = <VideoExtractor>[...?_byDomain[host]];

    for (final extractor in _extractors) {
      if (extractor.handlesAllHosts) {
        indexed.add(extractor);
      }
    }

    final seen = <String>{};

    indexed.sort((a, b) => b.priority.compareTo(a.priority));

    for (final extractor in indexed) {
      if (!seen.add(extractor.id)) {
        continue;
      }

      if (!extractor.canHandle(reference)) {
        continue;
      }

      yield extractor;
    }
  }

  VideoExtractor find(VideoReference reference) {
    for (final extractor in candidates(reference)) {
      return extractor;
    }

    throw VideoExtractionException(
      extractorId: 'registry',
      code: VideoExtractionErrorCode.noExtractor,
      message: 'No extractor can handle ${reference.url}',
    );
  }
}
