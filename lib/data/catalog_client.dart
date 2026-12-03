import 'dart:async';
import 'dart:isolate';

import 'package:http/http.dart' as http;

import '../domain/catalog.dart';
import '../domain/catalog_store.dart';
import 'catalog_normalizer.dart';
import 'conditional_download.dart';

/// Why a catalog refresh failed, which decides the text the player sees.
enum CatalogFailure {
  /// The source could not be reached, or a dataset stalled past the timeout.
  transport,

  /// The source answered with a status that could not supply a dataset.
  http,

  /// A response exceeded its byte limit, or the data failed validation.
  invalid,

  /// A valid download could not be stored locally.
  ///
  /// Only the catalog controller sets this; the client never does.
  save,
}

/// A failed catalog download, carrying its [kind] and a log-safe [message].
class CatalogException implements Exception {
  /// Creates an exception of [kind] described by [message].
  const CatalogException(this.message, this.kind);

  /// The cause of the failure.
  final CatalogFailure kind;

  /// A short description that never contains response bodies.
  final String message;
  @override
  String toString() => message;
}

/// An accepted normalized catalog and its usable tagged sources.
typedef CatalogDownload = ({CatalogSnapshot snapshot, CatalogSources sources});

/// Downloads and validates the catalog for one game mode.
class CatalogClient {
  /// Downloads with an optional [clock] to stamp observed catalogs.
  CatalogClient({required this._client, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _itemsMaxBytes = 32 * 1024 * 1024;
  static const _otherMaxBytes = 4 * 1024 * 1024;

  final http.Client _client;
  final DateTime Function() _clock;

  Future<({String body, String? etag})> _get(
    String route,
    String endpoint,
    CatalogSource? cached,
  ) async {
    try {
      final result = await fetchConditionalBytes(
        _client,
        Uri.https('json.tarkov.dev', '/$route/$endpoint'),
        maxBytes: endpoint == 'items' ? _itemsMaxBytes : _otherMaxBytes,
        timeout: const Duration(seconds: 30),
        etag: cached?.etag,
        accept: 'application/json',
      );
      return switch (result) {
        DownloadedBody(:final response, :final etag) => (
          body: response.body,
          etag: etag,
        ),
        DownloadNotModified(:final etag) => (body: cached!.body, etag: etag),
      };
    } on DownloadTooLarge {
      rethrow;
    } on DownloadHttpFailure {
      throw const CatalogException(
        'Catalog download failed',
        CatalogFailure.http,
      );
    } on Object {
      throw const CatalogException(
        'Catalog transport unavailable',
        CatalogFailure.transport,
      );
    }
  }

  /// Downloads a catalog, revalidating matching endpoint texts in [previous].
  ///
  /// The caller supplies only sources for [mode] and stores the result's
  /// snapshot and tagged source texts together.
  Future<CatalogDownload> fetch(
    GameMode mode, {
    CatalogSources previous = const {},
  }) async {
    final route = mode.catalogRoute;
    if (route == null) {
      throw const CatalogException(
        'Choose a mode before refreshing',
        CatalogFailure.invalid,
      );
    }
    final datasets = <String, String>{};
    final localization = <String, String>{};
    final errors = <String>[];
    final sources = <String, CatalogSource>{};
    Future<String> get(String endpoint) async {
      final (body: body, etag: etag) = await _get(
        route,
        endpoint,
        previous[endpoint],
      );
      if (etag != null) sources[endpoint] = (body: body, etag: etag);
      return body;
    }

    try {
      await Future.wait(
        catalogDatasets.map((key) async {
          datasets[key] = await get(key);
        }),
      );
      await Future.wait(
        catalogTranslations.map((key) async {
          try {
            localization[key] = await get('${key}_en');
          } on CatalogException {
            errors.add(key);
          }
        }),
      );
    } on DownloadTooLarge {
      throw const CatalogException(
        'Catalog response exceeds its decoded byte limit',
        CatalogFailure.invalid,
      );
    }
    final wire = CatalogWireCandidate(
      mode: mode,
      observedAt: _clock(),
      datasets: datasets,
      localization: localization,
      localizationErrors: errors,
    );
    final CatalogSnapshot snapshot;
    try {
      snapshot = await _normalizeOffRender(wire);
    } on Object {
      throw const CatalogException(
        'Catalog validation failed',
        CatalogFailure.invalid,
      );
    }
    for (final key in snapshot.localizationErrors) {
      sources.remove('${key}_en');
    }
    return (snapshot: snapshot, sources: sources);
  }
}

// The client's async scope also owns HTTP callbacks. Capture only the completed
// wire candidate here, never a client or its caller's database/widget context.
Future<CatalogSnapshot> _normalizeOffRender(CatalogWireCandidate wire) =>
    Isolate.run(() => normalizeCatalog(wire));
