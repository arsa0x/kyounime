import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import '../shared/content_gateway.dart';

/// State for browsing one installed extension as a content source.
final class ContentSourceController {
  ContentSourceController({required this.extensionId, ContentGateway? gateway})
    : _gateway =
          gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final String extensionId;
  final ContentGateway _gateway;

  final Signal<rust.ExtensionInfo?> extension = signal(null);
  final Signal<rust.CapabilityKind?> selectedCapability = signal(null);
  final Signal<List<rust.ContentSummary>> items = signal([]);
  final Signal<int> page = signal(1);
  final Signal<bool> hasNext = signal(false);
  final Signal<bool> isLoading = signal(false);
  final Signal<bool> isLoadingMore = signal(false);
  final Signal<Object?> error = signal(null);
  final Signal<String> query = signal('');

  int _requestVersion = 0;

  bool get supportsOngoing =>
      extension.value?.capabilities.contains(rust.CapabilityKind.ongoing) ??
      false;
  bool get supportsTrending =>
      extension.value?.capabilities.contains(rust.CapabilityKind.trending) ??
      false;
  bool get supportsSearch =>
      extension.value?.capabilities.contains(rust.CapabilityKind.search) ??
      false;

  List<rust.CapabilityKind> get listingCapabilities => [
    if (supportsOngoing) rust.CapabilityKind.ongoing,
    if (supportsTrending) rust.CapabilityKind.trending,
  ];

  Future<void> initialize() async {
    try {
      final extensions = await _gateway.listExtensions();
      final found = extensions.where((item) => item.id == extensionId);
      if (found.isEmpty) {
        throw StateError('Extension "$extensionId" is not installed.');
      }
      extension.value = found.first;

      final capabilities = listingCapabilities;
      if (capabilities.isNotEmpty) {
        await selectCapability(capabilities.first);
      } else if (supportsSearch) {
        selectedCapability.value = rust.CapabilityKind.search;
      } else {
        throw StateError(
          'This extension does not provide a browsing capability.',
        );
      }
    } catch (cause) {
      error.value = cause;
    }
  }

  Future<void> selectCapability(rust.CapabilityKind capability) async {
    if (capability == rust.CapabilityKind.search && !supportsSearch) return;
    if (capability == rust.CapabilityKind.ongoing && !supportsOngoing) return;
    if (capability == rust.CapabilityKind.trending && !supportsTrending) return;
    selectedCapability.value = capability;
    query.value = '';
    await _loadPage(reset: true);
  }

  Future<void> search(String value) async {
    if (!supportsSearch) return;
    query.value = value.trim();
    selectedCapability.value = rust.CapabilityKind.search;
    if (query.value.isEmpty) {
      final capabilities = listingCapabilities;
      if (capabilities.isNotEmpty) {
        await selectCapability(capabilities.first);
      } else {
        items.value = [];
        hasNext.value = false;
      }
      return;
    }
    await _loadPage(reset: true);
  }

  Future<void> refresh() => _loadPage(reset: true);

  Future<void> loadMore() async {
    if (isLoading.value || isLoadingMore.value || !hasNext.value) return;
    await _loadPage(reset: false);
  }

  Future<void> _loadPage({required bool reset}) async {
    final capability = selectedCapability.value;
    if (capability == null) return;
    if (capability == rust.CapabilityKind.search && query.value.isEmpty) return;

    final requestVersion = ++_requestVersion;
    final requestedPage = reset ? 1 : page.value + 1;
    if (reset) {
      isLoading.value = true;
      isLoadingMore.value = false;
      error.value = null;
    } else {
      isLoadingMore.value = true;
    }

    try {
      final result = switch (capability) {
        rust.CapabilityKind.ongoing => await _gateway.fetchOngoing(
          extensionId: extensionId,
          page: requestedPage,
        ),
        rust.CapabilityKind.trending => await _gateway.fetchTrending(
          extensionId: extensionId,
          page: requestedPage,
        ),
        rust.CapabilityKind.search => await _gateway.search(
          extensionId: extensionId,
          query: query.value,
          page: requestedPage,
        ),
        _ => throw StateError('Unsupported listing capability: $capability'),
      };

      if (requestVersion != _requestVersion) return;
      items.value = reset
          ? List.unmodifiable(result.items)
          : List.unmodifiable([...items.value, ...result.items]);
      page.value = requestedPage;
      hasNext.value = result.hasNext;
    } catch (cause) {
      if (requestVersion == _requestVersion) error.value = cause;
    } finally {
      if (requestVersion == _requestVersion) {
        isLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }
}
