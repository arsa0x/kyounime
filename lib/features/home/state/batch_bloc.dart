import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';

class BatchBloc extends Bloc<BatchEvent, BatchState> {
  final ScraperRepository repository;

  BatchBloc(this.repository) : super(BatchInitial()) {
    on<FetchBatch>((event, emit) async {
      try {
        emit(BatchLoding());
        final result = await repository.otakudesu.batch(page: event.page);
        emit(BatchLoaded(result));
      } catch (e) {
        emit(BatchError(e.toString()));
      }
    });
  }
}

// === state

sealed class BatchState extends Equatable {
  const BatchState();

  @override
  List<Object> get props => [];
}

final class BatchInitial extends BatchState {}

final class BatchLoding extends BatchState {}

final class BatchLoaded extends BatchState {
  final List<AnimeItem> animeList;
  const BatchLoaded(this.animeList);
}

final class BatchError extends BatchState {
  final String message;

  const BatchError(this.message);
}

// === event

sealed class BatchEvent extends Equatable {
  const BatchEvent();

  @override
  List<Object> get props => [];
}

class FetchBatch extends BatchEvent {
  final int page;

  const FetchBatch({this.page = 1});
}
