class CatalogItem {
  const CatalogItem({required this.id, required this.title, this.description, this.posterUrl});
  final String id;
  final String title;
  final String? description;
  final String? posterUrl;

  factory CatalogItem.fromJson(Map<String, dynamic> json) => CatalogItem(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String?,
    posterUrl: json['posterUrl'] as String?,
  );
}
