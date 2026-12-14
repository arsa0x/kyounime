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

  Future<void> initialize() async {
    isLoading.value = true;
    error.value = null;
    try {
      final installed = await _gateway.listExtensions();
      final matches = installed.where((item) => item.id == extensionId);
      if (matches.isEmpty) {
        throw StateError('Extension "$extensionId" is not installed.');
      }
      final source = matches.first;
      extension.value = source;

      if (!source.capabilities.contains(rust.CapabilityKind.details)) {
        throw StateError('This extension does not provide content details.');
      }

      details.value = await _gateway.fetchDetails(
        extensionId: extensionId,
        contentId: contentId,
      );
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }
}
