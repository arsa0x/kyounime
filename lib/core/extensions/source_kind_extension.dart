import 'package:kyounime/core/models/source_kind.dart';

extension AnimeSourceKindExtension on AnimeSourceKind {
  String toValue() => name;

  AnimeSourceKind fromValue(String value) {
    return AnimeSourceKind.values.firstWhere(
      (kind) => kind.name == value,
      orElse: () => throw ArgumentError('Unknown AnimeSourceKind: $value'),
    );
  }

  List<String> animeSourceKindValues() {
    return AnimeSourceKind.values.map((kind) => kind.name).toList();
  }
}
