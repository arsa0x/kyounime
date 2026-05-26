enum AnimeType {
  series,
  ova,
  movie,
  unknown;

  static AnimeType fromString(String type) {
    switch (type.toLowerCase()) {
      case "series":
        return AnimeType.series;
      default:
        return AnimeType.unknown;
    }
  }
}
