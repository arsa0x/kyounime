import 'package:kyounime/core/extensions/extension_failure.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

/// Typed data returned by a successful Playground execution.
sealed class PlaygroundData {
  const PlaygroundData();
}

/// Result shared by ongoing, trending, and search capabilities.
final class PageData extends PlaygroundData {
  const PageData(this.value);

  final rust.ContentPage value;
}

/// Metadata returned by the details capability.
final class DetailsData extends PlaygroundData {
  const DetailsData(this.value);

  final rust.ContentDetails value;
}

/// Episodes or chapters returned by the episodes capability.
final class EpisodesData extends PlaygroundData {
  const EpisodesData(this.value);

  final List<rust.Episode> value;
}

/// Streams or page images returned by the media capability.
final class MediaData extends PlaygroundData {
  const MediaData(this.value);

  final List<rust.MediaSource> value;
}

/// The outcome of an execution. Failures are values so a Playground session
/// can retain and display failed attempts just like successful executions.
sealed class PlaygroundOutcome {
  const PlaygroundOutcome();
}

final class PlaygroundSuccess extends PlaygroundOutcome {
  const PlaygroundSuccess(this.data);

  final PlaygroundData data;
}

final class PlaygroundError extends PlaygroundOutcome {
  const PlaygroundError({
    required this.error,
    required this.stackTrace,
  });

  /// Usually an [ExtensionFailure], but unexpected Dart errors are preserved
  /// too instead of being silently converted into strings.
  final Object error;
  final StackTrace stackTrace;
}
