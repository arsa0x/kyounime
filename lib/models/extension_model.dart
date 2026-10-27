enum ExtensionIcon { net, local }

class ExtensionIconModel {
  final ExtensionIcon from;
  final String url;

  const ExtensionIconModel({required this.url, this.from = ExtensionIcon.net});
}

class ExtensionModel {
  final String name;
  final String? description;
  final String? about;
  final ExtensionIconModel? icon;
  final List<String> capabilities;

  const ExtensionModel({
    required this.name,
    this.description,
    this.about,
    this.icon,
    this.capabilities = const [],
  });
}
