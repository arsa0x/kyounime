class Pagination<T> {
  final List<T> items;
  final bool hasNext;
  final int page;

  final Future<Pagination<T>> Function(int page)? _fetch;

  const Pagination({
    required this.items,
    required this.hasNext,
    required this.page,
    this._fetch,
  });

  Future<Pagination<T>> next() async {
    if (!hasNext) {
      throw StateError("There is no next page available.");
    }

    final fetch = _fetch;

    if (fetch == null) {
      throw StateError("Page loader context is not available.");
    }

    return fetch(page + 1);
  }
}
