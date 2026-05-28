import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class EpisodeBloc extends Bloc<EpisodeEvent, EpisodeState> {
  EpisodeBloc() : super(EpisodeInitial()) {
    on<EpisodeEvent>((event, emit) {});
  }
}

// === state

class EpisodeState extends Equatable {
  const EpisodeState();

  @override
  List<Object> get props => [];
}

final class EpisodeInitial extends EpisodeState {
  const EpisodeInitial();
}

// === event

class EpisodeEvent extends Equatable {
  const EpisodeEvent();

  @override
  List<Object> get props => [];
}
