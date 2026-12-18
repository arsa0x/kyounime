import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'package:kyounime/features/content/data/content_gateway.dart';

/// State for browsing one installed extension as a content source.
final class ContentSourceController {
  ContentSourceController({
    required this.extensionId,
    required this.contentKind,
    ContentGateway? gateway,
  }) : _gateway =
           gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final String extensionId;
  final rust.ContentKind contentKind;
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

  bool get supportsOngoing => _supports(rust.CapabilityKind.ongoing);
  bool get supportsTrending => _supports(rust.CapabilityKind.trending);
  bool get supportsComplete => _supports(rust.CapabilityKind.complete);
  bool get supportsUpcoming => _supports(rust.CapabilityKind.upcoming);
  bool get supportsSearch => _supports(rust.CapabilityKind.search);

  bool _supports(rust.CapabilityKind capability) =>
      extension.value?.capabilities.contains(capability) ?? false;

  List<rust.CapabilityKind> get listingCapabilities => [
    if (supportsOngoing) rust.CapabilityKind.ongoing,
    if (supportsTrending) rust.CapabilityKind.trending,
    if (supportsComplete) rust.CapabilityKind.complete,
    if (supportsUpcoming) rust.CapabilityKind.upcoming,
  ];

  Future<void> initialize() async {
    error.value = null;

    try {
      final extensions = await _gateway.listExtensions();
      final found = extensions.where((item) => item.id == extensionId);

      if (found.isEmpty) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadSection,
          sourceId: extensionId,
          message: 'This source is no longer installed. Install it again to continue.',
        );
      }

      final source = found.first;

      if (!source.contentKinds.contains(contentKind)) {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadSection,
          sourceId: extensionId,
          sourceName: source.name,
          message: 'This source does not support ${contentKind.name}.',
        );
      }

      extension.value = source;

      final capabilities = listingCapabilities;

      if (capabilities.isNotEmpty) {
        await selectCapability(capabilities.first);
      } else if (supportsSearch) {
        selectedCapability.value = rust.CapabilityKind.search;
      } else {
        throw ContentFailure.sourceUnavailable(
          operation: ContentOperation.loadSection,
          sourceId: extensionId,
          sourceName: source.name,
          message: 'This source does not provide a browsing capability.',
        );
      }
    } catch (cause) {
      error.value = ContentFailure.from(
        cause,
        operation: ContentOperation.loadSection,
        sourceId: extensionId,
        sourceName: extension.value?.name,
      );
    }
  }

  Future<void> selectCapability(rust.CapabilityKind capability) async {
    if (!_supports(capability)) return;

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
        _requestVersion++;
        items.value = [];
        page.value = 1;
        hasNext.value = false;
      }

      return;
    }

    await _loadPage(reset: true);
  }

  Future<void> refresh() => _loadPage(reset: true);

  Future<void> loadMore() async {
    if (isLoading.value || isLoadingMore.value || !hasNext.value) {
      return;
    }

    await _loadPage(reset: false);
  }

  Future<void> _loadPage({required bool reset}) async {
    final capability = selectedCapability.value;

    if (capability == null) return;

    if (capability == rust.CapabilityKind.search && query.value.isEmpty) {
      return;
    }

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
      final result = capability == rust.CapabilityKind.search
          ? await _gateway.search(
              extensionId: extensionId,
              query: query.value,
              page: requestedPage,
            )
          : await _gateway.fetchSection(
              extensionId: extensionId,
              contentKind: contentKind,
              capability: capability,
              page: requestedPage,
            );

      if (requestVersion != _requestVersion) return;

      items.value = reset
          ? List.unmodifiable(result.items)
          : List.unmodifiable([...items.value, ...result.items]);

      page.value = requestedPage;
      hasNext.value = result.hasNext;
    } catch (cause) {
      if (requestVersion == _requestVersion) {
        error.value = ContentFailure.from(
          cause,
          operation: capability == rust.CapabilityKind.search
              ? ContentOperation.search
              : ContentOperation.loadSection,
          sourceId: extensionId,
          sourceName: extension.value?.name,
        );
      }
    } finally {
      if (requestVersion == _requestVersion) {
        isLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }

  void dispose() {
    _requestVersion++;

    extension.dispose();
    selectedCapability.dispose();
    items.dispose();
    page.dispose();
    hasNext.dispose();
    isLoading.dispose();
    isLoadingMore.dispose();
    error.dispose();
    query.dispose();
  }
}
