import 'package:isar_community/isar.dart';
import 'package:kyounime/core/databases/anime_cache_db.dart';
import 'package:kyounime/core/utils/anime_item_mapper.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';
import 'package:kyounime_scraper/kyounime_scraper.dart';
import 'package:kyounime_scraper/providers/otakudesu.dart';

class ScraperRepository {
  final Otakudesu otakudesu;
  final Isar isar;
  final Animein animein;

  const ScraperRepository({
    required this.animein,
    required this.otakudesu,
    required this.isar,
  });

  static const cacheDuration = Duration(hours: 4);

  bool _isExpired(DateTime at) => DateTime.now().difference(at) > cacheDuration;

  Future<List<AnimeItem>> getOngoing({
    bool refresh = false,
    int page = 1,
  }) async {
    const cacheKey = "ongoing";
    final cache = await isar.animeCacheDbs
        .filter()
        .keyEqualTo(cacheKey)
        .findFirst();
    if (!refresh && cache != null && !_isExpired(cache.cachedAt)) {
      return cache.items.map((e) => e.toModel()).toList();
    }
    final result = await otakudesu.ongoing(page: page);

    final newCache = cache ?? AnimeCacheDb();

    newCache.key = cacheKey;
    newCache.cachedAt = DateTime.now();
    newCache.items = result.map((e) => e.toDb()).toList();

    await isar.writeTxn(() async {
      await isar.animeCacheDbs.put(newCache);
    });

    return result;
  }

  Future<List<AnimeItem>> getBatch({bool refresh = false, int page = 1}) async {
    const cacheKey = "batch";
    final cache = await isar.animeCacheDbs
        .filter()
        .keyEqualTo(cacheKey)
        .findFirst();
    if (!refresh && cache != null && !_isExpired(cache.cachedAt)) {
      return cache.items.map((e) => e.toModel()).toList();
    }
    final result = await otakudesu.batch(page: page);

    final newCache = cache ?? AnimeCacheDb();

    newCache.key = cacheKey;
    newCache.cachedAt = DateTime.now();
    newCache.items = result.map((e) => e.toDb()).toList();

    await isar.writeTxn(() async {
      await isar.animeCacheDbs.put(newCache);
    });

    return result;
  }

  Future<List<AnimeItem>> getTrend({bool refresh = false}) async {
    const cacheKey = "trend";
    final cache = await isar.animeCacheDbs
        .filter()
        .keyEqualTo(cacheKey)
        .findFirst();
    if (!refresh && cache != null && !_isExpired(cache.cachedAt)) {
      return cache.items.map((e) => e.toModel()).toList();
    }
    final result = await animein.trending();

    final newCache = cache ?? AnimeCacheDb();

    newCache.key = cacheKey;
    newCache.cachedAt = DateTime.now();
    newCache.items = result.map((e) => e.toDb()).toList();

    await isar.writeTxn(() async {
      await isar.animeCacheDbs.put(newCache);
    });

    return result;
  }
}
