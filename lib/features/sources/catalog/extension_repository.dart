import 'dart:convert';

/// A catalog source configured by the user.
///
/// Repository URLs are identities: adding the same URL twice is rejected,
/// while different repositories may publish the same extension id.
final class ExtensionRepository {
  const ExtensionRepository({required this.name, required this.url});

  final String name;
  final String url;

  factory ExtensionRepository.fromJson(Object? value) {
    if (value is! Map) throw const FormatException('Invalid repository entry.');
    final name = value['name'];
    final url = value['url'];
    if (name is! String || name.trim().isEmpty || url is! String) {
      throw const FormatException('Invalid repository entry.');
    }
    return ExtensionRepository(name: name.trim(), url: normalizeUrl(url));
  }

  Map<String, Object> toJson() => {'name': name, 'url': url};

  static String normalizeUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw FormatException('Repository URL must be a valid HTTPS URL.');
    }
    return uri.replace(path: uri.path.replaceFirst(RegExp(r'/+$'), '')).toString();
  }

  static List<ExtensionRepository> decodeList(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! List) throw const FormatException('Expected a repository list.');
    final repositories = <ExtensionRepository>[];
    final seen = <String>{};
    for (final item in decoded) {
      final repository = ExtensionRepository.fromJson(item);
      if (seen.add(repository.url)) repositories.add(repository);
    }
    return List.unmodifiable(repositories);
  }

  static String encodeList(Iterable<ExtensionRepository> repositories) =>
      jsonEncode(repositories.map((repository) => repository.toJson()).toList());
}
