import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class SearchQueryBloc extends Bloc<SearchQueryEvent, SearchQueryState> {
  final ScraperRepository repository;
  SearchQueryBloc(this.repository) : super(SearchQueryInitial()) {
    on<FetchQuery>((event, emit) async {
      try {
        emit(SearchQueryLoading());

        late List<AnimeItem> items;

        switch (event.source) {
          case AnimeSource.otakudesu:
            items = await repository.otakudesu.search(
              event.query,
              page: event.page ?? 1,
            );
          default:
            throw UnimplementedError;
        }
        emit(SearchQueryLoaded(items));
      } catch (e) {
        emit(SearchQueryError(e.toString()));
      }
    });
  }
}

// === state

class SearchQueryState extends Equatable {
  const SearchQueryState();

  @override
  List<Object> get props => [];
}

final class SearchQueryInitial extends SearchQueryState {
  const SearchQueryInitial();
}

final class SearchQueryLoading extends SearchQueryState {}

final class SearchQueryLoaded extends SearchQueryState {
  final List<AnimeItem> items;

  const SearchQueryLoaded(this.items);

  @override
  List<Object> get props => [items];
}

final class SearchQueryError extends SearchQueryState {
  final String message;

  const SearchQueryError(this.message);

  @override
  List<Object> get props => [message];
}

// === event

class SearchQueryEvent extends Equatable {
  const SearchQueryEvent();

  @override
  List<Object> get props => [];
}

class FetchQuery extends SearchQueryEvent {
  final String query;
  final int? page;
  final AnimeSource source;

  const FetchQuery({required this.query, this.page, required this.source});
}
