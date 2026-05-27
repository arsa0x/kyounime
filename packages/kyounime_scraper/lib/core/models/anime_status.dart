enum AnimeStatus {
  completed,
  ongoing,
  upcoming,
  unknown;

  static AnimeStatus fromString(String status) {
    switch (status.toLowerCase()) {
      case "finished":
        return AnimeStatus.completed;
      case "ongoing":
        return AnimeStatus.ongoing;
      default:
        return AnimeStatus.unknown;
    }
  }

  static String toStatusString(AnimeStatus status) {
    switch (status) {
      case completed:
        return "completed";
      case ongoing:
        return "ongoing";
      default:
        return "unknown";
    }
  }
}
