import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/kyounime_scraper.dart';

class TrendingBloc extends Bloc<TrendingEvent, TrendingState> {
  final Animein provider;

  TrendingBloc(this.provider) : super(TrendingInitial()) {
    on<FetchTrending>((event, emit) async {
      try {
        emit(TrendingLoding());
        final result = await provider.trending();
        emit(TrendingLoaded(result));
      } catch (e) {
        emit(TrendingError(e.toString()));
      }
    });
  }
}

// === state

sealed class TrendingState extends Equatable {
  const TrendingState();

  @override
  List<Object> get props => [];
}

final class TrendingInitial extends TrendingState {}

final class TrendingLoding extends TrendingState {}

final class TrendingLoaded extends TrendingState {
  final List<AnimeItem> animeList;
  const TrendingLoaded(this.animeList);
}

final class TrendingError extends TrendingState {
  final String message;

  const TrendingError(this.message);
}

// === event

sealed class TrendingEvent extends Equatable {
  const TrendingEvent();

  @override
  List<Object> get props => [];
}

class FetchTrending extends TrendingEvent {
  const FetchTrending();
}
