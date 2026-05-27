enum AnimeSource {
  animein,
  otakudesu,
  nekopoi;

  static String sourceToString(AnimeSource source) {
    switch (source) {
      case animein:
        return "animein";
      case otakudesu:
        return "otakudesu";
      case nekopoi:
        return "nekopoi";
    }
  }

  static AnimeSource fromString(String source) {
    switch (source) {
      case "animein":
        return animein;
      case "otakudesu":
        return otakudesu;
      case "nekopoi":
        return nekopoi;
      default:
        throw Exception("unkown source");
    }
  }
}
