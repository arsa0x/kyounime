import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

abstract interface class ExtensionCatalogGateway {
  Future<rust.CatalogListing> fetchCatalog({String? catalogUrl});

  Future<rust.InstallResult> install(String id, {String? catalogUrl});
}

/// Production adapter between the catalog controller and the Rust service.
final class ExtensionServiceCatalogGateway implements ExtensionCatalogGateway {
  const ExtensionServiceCatalogGateway(this.service);

  final ExtensionService service;

  @override
  Future<rust.CatalogListing> fetchCatalog({String? catalogUrl}) =>
      service.fetchCatalog(catalogUrl: catalogUrl);

  @override
  Future<rust.InstallResult> install(String id, {String? catalogUrl}) {
    return service.installCatalogExtension(id: id, catalogUrl: catalogUrl);
  }
}
