import 'package:flutter/material.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class InfiniteScrollGrid<T> extends StatefulWidget {
  const InfiniteScrollGrid({
    super.key,
    required this.initialPage,
    required this.itemBuilder,
    this.prefetchExtent = 400,
    this.maxAutoFillPages = 3,
  });

  /// First page returned by the provider.
  final Pagination<T> initialPage;

  /// Builds each item in the grid.
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Distance from the bottom at which the next page is requested.
  final double prefetchExtent;

  /// Maximum number of pages automatically fetched for one query.
  final int maxAutoFillPages;

  @override
  State<InfiniteScrollGrid<T>> createState() => _InfiniteScrollGridState<T>();
}

class _InfiniteScrollGridState<T> extends State<InfiniteScrollGrid<T>> {
  final ScrollController _scrollController = ScrollController();

  late Pagination<T> _pagination;
  late List<T> _items;

  bool _isLoading = false;
  Object? _loadError;

  /// Number of pages fetched automatically for this grid instance.
  int _autoFillPages = 0;

  /// Prevents an empty page from repeatedly triggering auto-fill.
  bool _autoFillBlocked = false;

  @override
  void initState() {
    super.initState();

    _setInitialPage(widget.initialPage);
    _scrollController.addListener(_onScroll);

    _scheduleViewportCheck();
  }

  @override
  void didUpdateWidget(covariant InfiniteScrollGrid<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The parent should provide a ValueKey for the search/source parameters.
    // If the initial page changes, reset the pagination state.
    if (!identical(widget.initialPage, oldWidget.initialPage)) {
      _setInitialPage(widget.initialPage);
      _scheduleViewportCheck();
    }
  }

  void _setInitialPage(Pagination<T> page) {
    _pagination = page;
    _items = List<T>.of(page.items);
    _isLoading = false;
    _loadError = null;
    _autoFillPages = 0;
    _autoFillBlocked = false;
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();

    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoading) return;

    final position = _scrollController.position;

    if (!position.hasContentDimensions) return;

    // Avoid using the scroll listener to repeatedly fetch pages when the
    // grid is effectively unable to scroll. The viewport check handles that.
    if (position.maxScrollExtent <= 32) return;

    if (position.extentAfter <= widget.prefetchExtent) {
      _loadNextPage();
    }
  }

  void _scheduleViewportCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _checkViewport();
      }
    });
  }

  void _checkViewport() {
    if (!mounted ||
        _isLoading ||
        !_pagination.hasNext ||
        _autoFillBlocked ||
        _autoFillPages >= widget.maxAutoFillPages) {
      return;
    }

    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;

    if (!position.hasContentDimensions) {
      _scheduleViewportCheck();
      return;
    }

    // If the remaining scrollable area is too small, automatically fetch
    // another page. This also works when the user cannot meaningfully scroll.
    if (position.extentAfter <= widget.prefetchExtent) {
      _loadNextPage(automatic: true);
    }
  }

  Future<void> _loadNextPage({bool automatic = false}) async {
    if (!mounted || _isLoading || !_pagination.hasNext) return;

    if (automatic) {
      if (_autoFillBlocked || _autoFillPages >= widget.maxAutoFillPages) {
        return;
      }

      _autoFillPages++;
    }

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final nextPage = await _pagination.next();

      if (!mounted) return;

      final nextItems = nextPage.items;

      setState(() {
        _pagination = nextPage;
        _items.addAll(nextItems);

        // An empty page with hasNext=true should not trigger an automatic
        // request loop. The user can still try the next page manually.
        _autoFillBlocked = nextItems.isEmpty && nextPage.hasNext;
      });
    } catch (error, stackTrace) {
      debugPrint('InfiniteScrollGrid: failed to load next page: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _loadError = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        // Check again after Flutter has laid out the newly appended items.
        _scheduleViewportCheck();
      }
    }
  }

  Widget _buildFooter(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not load more anime.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              FilledButton.tonal(
                onPressed: () => _loadNextPage(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_pagination.hasNext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: () => _loadNextPage(),
            icon: const Icon(Icons.expand_more),
            label: const Text('Load more'),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          "You've reached the end",
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      key: const PageStorageKey<String>('infinite-scroll-grid'),
      controller: _scrollController,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 130,
              childAspectRatio: 130 / 190,
              crossAxisSpacing: 9,
              mainAxisSpacing: 9,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => widget.itemBuilder(context, _items[index]),
              childCount: _items.length,
            ),
          ),
        ),
        SliverToBoxAdapter(child: _buildFooter(context)),
      ],
    );
  }
}
