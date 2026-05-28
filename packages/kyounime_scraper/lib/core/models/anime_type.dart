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

  static String toTypeString(AnimeType type) {
    switch (type) {
      case series:
        return "Series";
      default:
        return "Unknown";
    }
  }
}
