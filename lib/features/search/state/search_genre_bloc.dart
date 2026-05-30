import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class SearchGenreBloc extends Bloc<SearchGenreEvent, SearchGenreState> {
  final ScraperRepository repository;
  SearchGenreBloc(this.repository) : super(SearchGenreInitial()) {
    on<FetchGenre>((event, emit) async {
      try {
        emit(SearchGenreLoading());

        late List<AnimeItem> items;

        switch (event.source) {
          case AnimeSource.otakudesu:
            items = await repository.otakudesu.genre(
              event.id,
              page: event.page ?? 1,
            );
          default:
            throw UnimplementedError;
        }
        emit(SearchGenreLoaded(items));
      } catch (e) {
        emit(SearchGenreError(e.toString()));
      }
    });
  }
}

// === state

class SearchGenreState extends Equatable {
  const SearchGenreState();

  @override
  List<Object> get props => [];
}

final class SearchGenreInitial extends SearchGenreState {
  const SearchGenreInitial();
}

final class SearchGenreLoading extends SearchGenreState {}

final class SearchGenreLoaded extends SearchGenreState {
  const SearchGenreLoaded(this.items);

  final List<AnimeItem> items;

  @override
  List<Object> get props => [items];
}

final class SearchGenreError extends SearchGenreState {
  const SearchGenreError(this.message);

  final String message;

  @override
  List<Object> get props => [message];
}

// === event

class SearchGenreEvent extends Equatable {
  const SearchGenreEvent();

  @override
  List<Object> get props => [];
}

class FetchGenre extends SearchGenreEvent {
  final String id;
  final int? page;
  final AnimeSource source;

  const FetchGenre({required this.id, required this.source, this.page});
}
