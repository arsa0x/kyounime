import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime_episode.dart';

class EpisodeBloc extends Bloc<EpisodeEvent, EpisodeState> {
  final ScraperRepository repository;
  EpisodeBloc(this.repository) : super(EpisodeInitial()) {
    on<FetchEpisode>((event, emit) async {
      try {
        emit(EpisodeLoading());
        final result = await repository.animein.episode(
          event.url,
          page: event.page,
        );
        emit(EpisodeLoaded(episode: result));
      } catch (e) {
        emit(EpisodeError(message: e.toString()));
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

  const EpisodeLoaded({required this.episode});

  @override
  List<Object> get props => [episode];
}

final class EpisodeError extends EpisodeState {
  final String message;
  const EpisodeError({required this.message});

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

  const FetchEpisode({required this.url, this.page = 0});

  @override
  List<Object> get props => [url, page];
}
