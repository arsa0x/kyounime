import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';

class OngoingBloc extends Bloc<OngoingEvent, OngoingState> {
  final ScraperRepository repository;

  OngoingBloc(this.repository) : super(OngoingInitial()) {
    on<FetchOngoing>((event, emit) async {
      try {
        emit(OngoingLoding());
        final result = await repository.otakudesu.ongoing(page: event.page);
        emit(OngoingLoaded(result));
      } catch (e) {
        emit(OngoingError(e.toString()));
      }
    });
  }
}

// === state

sealed class OngoingState extends Equatable {
  const OngoingState();

  @override
  List<Object> get props => [];
}

final class OngoingInitial extends OngoingState {}

final class OngoingLoding extends OngoingState {}

final class OngoingLoaded extends OngoingState {
  final List<AnimeItem> animeList;
  const OngoingLoaded(this.animeList);
}

final class OngoingError extends OngoingState {
  final String message;

  const OngoingError(this.message);
}

// === event

sealed class OngoingEvent extends Equatable {
  const OngoingEvent();

  @override
  List<Object> get props => [];
}

class FetchOngoing extends OngoingEvent {
  final int page;

  const FetchOngoing({this.page = 1});
}
