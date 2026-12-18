import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'package:kyounime/features/content/data/content_gateway.dart';

/// Loads extension metadata and details for a content title.
///
/// Episode/chapter media is intentionally owned by the Player or Reader page.
final class ContentDetailsController {
  ContentDetailsController({
    required this.extensionId,
    required this.contentId,
    ContentGateway? gateway,
  }) : _gateway =
           gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final String extensionId;
  final String contentId;
  final ContentGateway _gateway;

  final Signal<rust.ExtensionInfo?> extension = signal(null);
  final Signal<rust.ContentDetails?> details = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestVersion = 0;
  bool _disposed = false;

  Future<void> initialize() async {
    if (_disposed) return;

    final requestVersion = ++_requestVersion;
    isLoading.value = true;
    error.value = null;
    extension.value = null;
    details.value = null;

    try {
      final installed = await _gateway.listExtensions();
      if (!_isCurrent(requestVersion)) return;

      final matches = installed.where((item) => item.id == extensionId);
      if (matches.isEmpty) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadDetails,
          sourceId: extensionId,
          message: 'This source is no longer installed. Install it again to continue.',
        );
      }
      final source = matches.first;
      extension.value = source;

      if (!source.capabilities.contains(rust.CapabilityKind.details)) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadDetails,
          sourceId: extensionId,
          sourceName: source.name,
          message: 'This source does not provide content details.',
        );
      }

      final result = await _gateway.fetchDetails(
        extensionId: extensionId,
        contentId: contentId,
      );
      if (!_isCurrent(requestVersion)) return;

      details.value = result;
    } catch (cause) {
      if (_isCurrent(requestVersion)) {
        error.value = ContentFailure.from(
          cause,
          operation: ContentOperation.loadDetails,
          sourceId: extensionId,
          sourceName: extension.value?.name,
        );
      }
    } finally {
      if (_isCurrent(requestVersion)) isLoading.value = false;
    }
  }

  bool _isCurrent(int requestVersion) =>
      !_disposed && requestVersion == _requestVersion;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _requestVersion++;

    extension.dispose();
    details.dispose();
    isLoading.dispose();
    error.dispose();
  }
}
