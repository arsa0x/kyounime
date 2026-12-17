import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/models/section_entry.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

/// Owns source-aware search state for one content kind.
final class ContentSearchController {
  ContentSearchController(
    this._gateway, {
    required this.contentKind,
  }) : _genreGateway = _gateway is GenreContentGateway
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
  final Signal<bool> isLoading = signal(false);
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
      selectedSource?.capabilities.contains(rust.CapabilityKind.search) ?? false;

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
    if (genreId != null &&
        !genres.value.any((genre) => genre.id == genreId)) {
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
    isLoading.value = true;
    isSearchActive.value = true;
    error.value = null;
    results.value = [];
    hasNext.value = false;

    try {
      final page = genreId == null
          ? await _gateway.search(
              extensionId: source.id,
              query: normalizedQuery,
              page: 1,
            )
          : await _genreGateway!.searchByGenre(
              extensionId: source.id,
              genreId: genreId,
              contentKind: contentKind,
              page: 1,
            );

      if (requestId != _requestId) return;

      results.value = List.unmodifiable(
        page.items.map(
          (content) => SectionEntry(extension: source, content: content),
        ),
      );
      hasNext.value = page.hasNext;
    } catch (cause) {
      if (requestId == _requestId) error.value = cause;
    } finally {
      if (requestId == _requestId) isLoading.value = false;
    }
  }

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
    hasNext.value = false;
    isLoading.value = false;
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
    isLoading.dispose();
    hasNext.dispose();
    isSearchActive.dispose();
    error.dispose();
  }
}
