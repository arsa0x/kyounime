import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class DetailBloc extends Bloc<DetailEvent, DetailState> {
  final ScraperRepository repository;

  DetailBloc(this.repository) : super(DetailInitial()) {
    on<FetchDetail>((event, emit) async {
      try {
        emit(DetailLoading());
        late Anime result;

        switch (event.item.source) {
          case AnimeSource.animein:
            result = await repository.animein.detail(event.item);
          case AnimeSource.otakudesu:
            result = await repository.otakudesu.detail(event.item);
          case AnimeSource.nekopoi:
            throw UnimplementedError;
        }
        emit(DetailLoaded(result));
      } catch (e) {
        emit(DetailError(e.toString()));
      }
    });
  }
}

// === state

class DetailState extends Equatable {
  const DetailState();

  @override
  List<Object> get props => [];
}

final class DetailInitial extends DetailState {}

final class DetailLoading extends DetailState {}

final class DetailLoaded extends DetailState {
  const DetailLoaded(this.anime);
  final Anime anime;

  @override
  List<Object> get props => [anime];
}

final class DetailError extends DetailState {
  const DetailError(this.message);
  final String message;

  @override
  List<Object> get props => [message];
}

// === event

class DetailEvent extends Equatable {
  const DetailEvent();

  @override
  List<Object> get props => [];
}

class FetchDetail extends DetailEvent {
  const FetchDetail({required this.item});
  final AnimeItem item;
}
