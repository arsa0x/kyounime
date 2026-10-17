/// Canonical paths used by the application router and navigation call sites.
abstract final class AppRoutePaths {
  static const search = '/search';
  static const sourceSettings = '/settings/source';
  static const plugins = '/settings/plugins';

  static const manga = '/manga';
  static const anime = '/anime';
  static const animeDetail = '/anime/detail/:source/:id';
  static const animeWatch = 'watch/:episodeId';
  static const home = '/home';
  static const bookmark = '/bookmark';
  static const user = '/user';
}
