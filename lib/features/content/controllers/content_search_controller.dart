import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/models/section_entry.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

/// Owns source-aware search state for one content kind.
final class ContentSearchController {
  ContentSearchController(this._gateway, {required this.contentKind})
    : _genreGateway = _gateway is GenreContentGateway
          ? _gateway as GenreContentGateway
          : null;

  final ContentGateway _gateway;
  final GenreContentGateway? _genreGateway;
  final rust.ContentKind contentKind;

  final Signal<List<rust.ExtensionInfo>> sources = signal([]);
  final Signal<String?> selectedSourceId = signal(null);
  final Signal<List<rust.Genre>> genres = signal([]);
  final Signal<String?> selectedGenreId = signal(null);
  final Signal<String> query = signal('');
  final Signal<List<SectionEntry>> results = signal([]);
  final Signal<int> page = signal(1);
  final Signal<bool> isLoading = signal(false);
  final Signal<bool> isLoadingMore = signal(false);
  final Signal<bool> hasNext = signal(false);
  final Signal<bool> isSearchActive = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestId = 0;

  rust.ExtensionInfo? get selectedSource {
    final id = selectedSourceId.value;
    if (id == null) return null;
    for (final source in sources.value) {
      if (source.id == id) return source;
    }
    return null;
  }

  bool get supportsTextSearch =>
      selectedSource?.capabilities.contains(rust.CapabilityKind.search) ??
      false;

  bool get supportsGenreSearch {
    final source = selectedSource;
    return source != null &&
        _genreGateway != null &&
        source.capabilities.contains(rust.CapabilityKind.genres) &&
        source.capabilities.contains(rust.CapabilityKind.genreSearch);
  }

  Future<void> initialize(List<rust.ExtensionInfo> extensions) async {
    sources.value = List.unmodifiable(
      extensions.where(
        (source) =>
            source.contentKinds.contains(contentKind) &&
            (source.capabilities.contains(rust.CapabilityKind.search) ||
                (source.capabilities.contains(rust.CapabilityKind.genres) &&
                    source.capabilities.contains(
                      rust.CapabilityKind.genreSearch,
                    ))),
      ),
    );

    selectedSourceId.value = sources.value.firstOrNull?.id;
    await _loadGenres();
  }

  Future<void> selectSource(String? sourceId) async {
    if (sourceId == null ||
        !sources.value.any((source) => source.id == sourceId) ||
        selectedSourceId.value == sourceId) {
      return;
    }

    selectedSourceId.value = sourceId;
    _resetSearch(clearGenres: true);
    await _loadGenres();
  }

  void updateQuery(String value) {
    query.value = value;
    if (value.trim().isNotEmpty && selectedGenreId.value != null) {
      selectedGenreId.value = null;
    }
    _resetResults();
  }

  void selectGenre(String? genreId) {
    if (genreId != null && !genres.value.any((genre) => genre.id == genreId)) {
      return;
    }

    selectedGenreId.value = genreId;
    if (genreId != null) query.value = '';
    _resetResults();
  }

  Future<void> submit() async {
    final source = selectedSource;
    final normalizedQuery = query.value.trim();
    final genreId = selectedGenreId.value;

    if (source == null || (normalizedQuery.isEmpty && genreId == null)) {
      return;
    }

    if (normalizedQuery.isNotEmpty && !supportsTextSearch) return;
    if (genreId != null && !supportsGenreSearch) return;

    final requestId = ++_requestId;
    page.value = 1;
    isLoading.value = true;
    isLoadingMore.value = false;
    isSearchActive.value = true;
    error.value = null;
    results.value = [];
    hasNext.value = false;

    try {
      final result = await _fetchPage(
        source: source,
        query: normalizedQuery,
        genreId: genreId,
        page: 1,
      );

      if (requestId != _requestId) return;

      results.value = _toEntries(source, result.items);
      hasNext.value = result.hasNext && result.items.isNotEmpty;
    } catch (cause) {
      if (requestId == _requestId) {
        error.value = ContentFailure.from(
          cause,
          operation: ContentOperation.search,
          sourceId: source.id,
          sourceName: source.name,
        );
      }
    } finally {
      if (requestId == _requestId) isLoading.value = false;
    }
  }

  /// Loads the next result page without discarding the already loaded items.
  ///
  /// A failed request leaves [page] and [hasNext] unchanged so the same page
  /// can be retried. Empty pages are treated as the end of the result set.
  Future<void> loadMore() async {
    final source = selectedSource;
    if (!isSearchActive.value ||
        source == null ||
        !hasNext.value ||
        isLoading.value ||
        isLoadingMore.value) {
      return;
    }

    final requestId = ++_requestId;
    final requestedPage = page.value + 1;
    final normalizedQuery = query.value.trim();
    final genreId = selectedGenreId.value;

    isLoadingMore.value = true;
    error.value = null;

    try {
      final result = await _fetchPage(
        source: source,
        query: normalizedQuery,
        genreId: genreId,
        page: requestedPage,
      );

      if (requestId != _requestId) return;

      if (result.items.isEmpty) {
        hasNext.value = false;
        return;
      }

      final existingIds = results.value
          .map((entry) => entry.content.id)
          .toSet();
      final newEntries = _toEntries(
        source,
        result.items,
      ).where((entry) => existingIds.add(entry.content.id));

      results.value = List.unmodifiable([...results.value, ...newEntries]);
      page.value = requestedPage;
      hasNext.value = result.hasNext;
    } catch (cause) {
      if (requestId == _requestId) {
        error.value = ContentFailure.from(
          cause,
          operation: ContentOperation.search,
          sourceId: source.id,
          sourceName: source.name,
        );
      }
    } finally {
      if (requestId == _requestId) isLoadingMore.value = false;
    }
  }

  Future<rust.ContentPage> _fetchPage({
    required rust.ExtensionInfo source,
    required String query,
    required String? genreId,
    required int page,
  }) {
    return genreId == null
        ? _gateway.search(
            extensionId: source.id,
            query: query,
            page: page,
          )
        : _genreGateway!.searchByGenre(
            extensionId: source.id,
            genreId: genreId,
            contentKind: contentKind,
            page: page,
          );
  }

  List<SectionEntry> _toEntries(
    rust.ExtensionInfo source,
    List<rust.ContentSummary> items,
  ) => [
    for (final content in items)
      SectionEntry(extension: source, content: content),
  ];

  void clear() {
    query.value = '';
    selectedGenreId.value = null;
    _resetResults();
  }

  Future<void> _loadGenres() async {
    final source = selectedSource;
    if (!supportsGenreSearch || source == null) {
      genres.value = [];
      selectedGenreId.value = null;
      return;
    }

    try {
      final available = await _genreGateway!.fetchGenres(
        extensionId: source.id,
        contentKind: contentKind,
      );
      if (selectedSourceId.value == source.id) {
        genres.value = List.unmodifiable(available);
      }
    } catch (_) {
      if (selectedSourceId.value == source.id) genres.value = [];
    }
  }

  void _resetResults() {
    _requestId++;
    results.value = [];
    page.value = 1;
    hasNext.value = false;
    isLoading.value = false;
    isLoadingMore.value = false;
    isSearchActive.value = false;
    error.value = null;
  }

  void _resetSearch({bool clearGenres = false}) {
    query.value = '';
    selectedGenreId.value = null;
    if (clearGenres) genres.value = [];
    _resetResults();
  }

  void dispose() {
    _requestId++;
    sources.dispose();
    selectedSourceId.dispose();
    genres.dispose();
    selectedGenreId.dispose();
    query.dispose();
    results.dispose();
    page.dispose();
    isLoading.dispose();
    isLoadingMore.dispose();
    hasNext.dispose();
    isSearchActive.dispose();
    error.dispose();
  }
}
