import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime_episode.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';

class EpisodeBloc extends Bloc<EpisodeEvent, EpisodeState> {
  final ScraperRepository repository;
  EpisodeBloc(this.repository) : super(EpisodeInitial()) {
    on<FetchEpisode>((event, emit) async {
      try {
        emit(EpisodeLoading());
        late AnimeEpisode result;

        switch (event.source) {
          case AnimeSource.animein:
            result = await repository.animein.episode(event.url);
          case AnimeSource.otakudesu:
            result = await repository.otakudesu.episode(event.url);
          case AnimeSource.nekopoi:
            throw UnimplementedError;
        }
        emit(EpisodeLoaded(result));
      } catch (e) {
        emit(EpisodeError(e.toString()));
      }
    });
  }
}

// === state

class EpisodeState extends Equatable {
  const EpisodeState();

  @override
  List<Object> get props => [];
}

final class EpisodeInitial extends EpisodeState {}

final class EpisodeLoading extends EpisodeState {}

final class EpisodeLoaded extends EpisodeState {
  final AnimeEpisode episode;

  const EpisodeLoaded(this.episode);

  @override
  List<Object> get props => [episode];
}

final class EpisodeError extends EpisodeState {
  final String message;
  const EpisodeError(this.message);

  @override
  List<Object> get props => [message];
}

// === event

class EpisodeEvent extends Equatable {
  const EpisodeEvent();

  @override
  List<Object> get props => [];
}

class FetchEpisode extends EpisodeEvent {
  final String url;
  final int page;
  final AnimeSource source;

  const FetchEpisode({required this.url, this.page = 0, required this.source});

  @override
  List<Object> get props => [url, page];
}
