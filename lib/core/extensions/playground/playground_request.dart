import 'package:kyounime/src/rust/api/types.dart' as rust;

/// A typed request to execute one capability of an installed extension.
sealed class PlaygroundRequest {
  const PlaygroundRequest({required this.extensionId});

  final String extensionId;
}

/// Fetches the currently airing anime or recently updated manga.
final class OngoingRequest extends PlaygroundRequest {
  const OngoingRequest({required super.extensionId, required this.page});

  final int page;
}

/// Fetches trending content.
final class TrendingRequest extends PlaygroundRequest {
  const TrendingRequest({required super.extensionId, required this.page});

  final int page;
}

/// Searches one extension.
final class SearchRequest extends PlaygroundRequest {
  const SearchRequest({
    required super.extensionId,
    required this.query,
    required this.page,
  });

  final String query;
  final int page;
}

/// Fetches metadata for one title.
final class DetailsRequest extends PlaygroundRequest {
  const DetailsRequest({
    required super.extensionId,
    required this.contentId,
  });

  final String contentId;
}

/// Fetches episodes or chapters for one title.
final class EpisodesRequest extends PlaygroundRequest {
  const EpisodesRequest({
    required super.extensionId,
    required this.contentId,
  });

  final String contentId;
}

/// Fetches playable streams or page images for one episode or chapter.
final class MediaRequest extends PlaygroundRequest {
  const MediaRequest({
    required super.extensionId,
    required this.contentId,
    required this.episodeId,
  });

  final String contentId;
  final String episodeId;
}

/// Converts the native capability enum into the matching Playground request
/// type only when a request can be fully described by the supplied arguments.
///
/// This helper is intentionally not provided: each capability has different
/// required arguments, so callers should construct its concrete request type.
