import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime/core/services/locator.dart';
import 'package:kyounime_scraper/core/models/anime_source.dart';
import 'package:kyounime_scraper/core/models/genre.dart';

class GenresCubit extends Cubit<List<Genre>> {
  GenresCubit() : super([]);
  final repository = locator<ScraperRepository>();

  Future<void> getGenres(AnimeSource source) async {
    late List<Genre> genres;
    switch (source) {
      case AnimeSource.otakudesu:
        genres = repository.otakudesu.genreList();
      default:
        throw UnimplementedError;
    }
    emit(genres);
  }
}
