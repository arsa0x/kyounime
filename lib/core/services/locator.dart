import 'package:get_it/get_it.dart';
import 'package:kyounime/core/repository/isar_repository.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime/features/detail/state/detail_bloc.dart';
import 'package:kyounime/features/detail/state/episode_bloc.dart';
import 'package:kyounime/features/home/state/batch_bloc.dart';
import 'package:kyounime/features/home/state/ongoing_bloc.dart';
import 'package:kyounime_scraper/core/client/client.dart';
import 'package:kyounime_scraper/kyounime_scraper.dart';
import 'package:kyounime_scraper/providers/otakudesu.dart';

final locator = GetIt.instance;

Future<void> initLocator() async {
  // services
  locator.registerLazySingleton<Client>(() => Client());
  locator.registerLazySingleton<Otakudesu>(() => Otakudesu(locator()));
  locator.registerLazySingleton<Animein>(() => Animein(locator()));

  // repository
  locator.registerLazySingleton<ScraperRepository>(
    () => ScraperRepository(
      otakudesu: locator(),
      animein: locator(),
      isar: IsarRepository.isar,
    ),
  );

  // state
  locator.registerLazySingleton(() => OngoingBloc(locator()));
  locator.registerLazySingleton(() => BatchBloc(locator()));

  locator.registerFactory(() => DetailBloc(locator()));
  locator.registerFactory(() => EpisodeBloc(locator()));
}
