class PluginManifest {
  const PluginManifest({required this.id, required this.name, required this.version, required this.apiVersion, required this.entry});
  final String id;
  final String name;
  final String version;
  final int apiVersion;
  final String entry;

  factory PluginManifest.fromJson(Map<String, dynamic> json) {
    final id = json['id'], name = json['name'], version = json['version'];
    final apiVersion = json['apiVersion'], entry = json['entry'];
    if (id is! String || name is! String || version is! String || apiVersion is! int || entry is! String) {
      throw const FormatException('Manifest fields have invalid types.');
    }
    return PluginManifest(id: id, name: name, version: version, apiVersion: apiVersion, entry: entry);
  }
}
