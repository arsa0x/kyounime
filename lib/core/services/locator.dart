import 'package:get_it/get_it.dart';
import 'package:kyounime/core/repository/isar_repository.dart';
import 'package:kyounime/core/repository/scraper_repository.dart';
import 'package:kyounime_scraper/core/client/client.dart';
import 'package:kyounime_scraper/kyounime_scraper.dart';
import 'package:kyounime_scraper/providers/otakudesu.dart';

final sl = GetIt.instance;

Future<void> initLocator() async {
  sl.registerLazySingleton<Client>(() => Client());
  sl.registerLazySingleton<Otakudesu>(() => Otakudesu(sl()));
  sl.registerLazySingleton<Animein>(() => Animein(sl()));
  sl.registerLazySingleton<ScraperRepository>(
    () => ScraperRepository(
      otakudesu: sl(),
      animein: sl(),
      isar: IsarRepository.isar,
    ),
  );
}
