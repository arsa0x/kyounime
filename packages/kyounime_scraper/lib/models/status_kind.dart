enum AnimeStatusKind {
  ongoing,
  complete,
  upcoming,
  unknown;

  static AnimeStatusKind fromString(String kind) {
    switch (kind.toLowerCase()) {
      case "ongoing":
        return AnimeStatusKind.ongoing;
      case "completed" || "complete":
        return AnimeStatusKind.complete;
      default:
        return AnimeStatusKind.unknown;
    }
  }
}
