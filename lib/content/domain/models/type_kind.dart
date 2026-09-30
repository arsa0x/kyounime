enum AnimeTypeKind {
  tv,
  ova,
  ona,
  movie,
  hentai,
  unknown;

  static AnimeTypeKind fromString(String kind) {
    switch (kind.toLowerCase()) {
      case "series" || "tv":
        return AnimeTypeKind.tv;
      case "ova":
        return AnimeTypeKind.ova;
      case "ona":
        return AnimeTypeKind.ona;
      default:
        return AnimeTypeKind.unknown;
    }
  }
}
