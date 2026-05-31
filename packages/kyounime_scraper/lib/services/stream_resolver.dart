// class StreamResolver {
//   final ExtractorRegistry registry;

//   StreamResolver(this.registry);

//   Future<List<AnimeStream>> resolve(String embedUrl) async {
//     final extractor = registry.find(embedUrl);

//     if (extractor == null) {
//       throw UnsupportedExtractorException(embedUrl);
//     }

//     return extractor.extract(embedUrl);
//   }
// }
