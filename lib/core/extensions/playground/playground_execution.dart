import 'playground_request.dart';
import 'playground_result.dart';

/// One completed Playground attempt, whether it succeeded or failed.
final class PlaygroundExecution {
  const PlaygroundExecution({
    required this.request,
    required this.startedAt,
    required this.duration,
    required this.outcome,
  });

  final PlaygroundRequest request;
  final DateTime startedAt;
  final Duration duration;
  final PlaygroundOutcome outcome;

  bool get succeeded => outcome is PlaygroundSuccess;

  bool get failed => outcome is PlaygroundError;
}
