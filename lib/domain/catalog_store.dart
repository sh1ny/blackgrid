import 'catalog.dart';

/// A stored validator and the source text it identifies.
typedef CatalogSource = ({String etag, String body});

/// Tagged source texts, keyed by endpoint, for one mode's active catalog.
typedef CatalogSources = Map<String, CatalogSource>;

abstract interface class CatalogStore {
  Future<CatalogSnapshot?> loadCatalog(GameMode mode);

  /// Loads only the active source texts and validators for [mode].
  Future<CatalogSources> loadCatalogSources(GameMode mode);

  /// Commits the normalized [snapshot] and its matching [sources] together.
  Future<void> commitCatalog(
    CatalogSnapshot snapshot, {
    CatalogSources sources = const {},
  });
}
