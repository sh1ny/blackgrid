import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../domain/catalog.dart';
import '../domain/catalog_store.dart';
import '../domain/decision.dart';
import '../domain/settings.dart';
import '../domain/import_preview.dart';
import '../domain/local_stats.dart';
import '../domain/local_progress.dart';
import '../domain/local_progress_store.dart';
import '../domain/progress_id.dart';
import '../domain/raid_lifecycle.dart';
import '../domain/progress_wipe_store.dart';
import '../domain/quest_state_aliases.dart';
import '../domain/task_log_events.dart';
import 'game_log/session_folders.dart';

part 'database.g.dart';
part 'database_progress.dart';

class Preferences extends Table {
  IntColumn get id => integer()();
  TextColumn get payload => text()();
  @override
  Set<Column> get primaryKey => {id};
}

class PinRecords extends Table {
  TextColumn get mapId => text()();
  TextColumn get pinId => text()();
  TextColumn get payload => text()();
  @override
  Set<Column> get primaryKey => {mapId, pinId};
}

class ActivityRecords extends Table {
  TextColumn get itemId => text()();
  TextColumn get mode => text()();
  TextColumn get source => text()();
  DateTimeColumn get observedAt => dateTime()();
  IntColumn get revision => integer()();
  TextColumn get verdict => text().nullable()();
  @override
  Set<Column> get primaryKey => {itemId, mode};
}

class CatalogRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get cacheKey => text()();
  TextColumn get revision => text()();
  TextColumn get payload => text()();
  TextColumn get sourceCache => text().nullable()();
  @override
  List<Set<Column>> get uniqueKeys => [
    {cacheKey, revision},
  ];
}

class ActiveCatalogs extends Table {
  TextColumn get cacheKey => text()();
  IntColumn get recordId => integer().references(CatalogRecords, #id)();
  @override
  Set<Column> get primaryKey => {cacheKey};
}

class ImportRecords extends Table {
  TextColumn get digest => text()();
  IntColumn get formatVersion => integer()();
  DateTimeColumn get importedAt => dateTime()();
  IntColumn get recordCount => integer()();
  @override
  Set<Column> get primaryKey => {digest};
}

/// One cached item icon: its source link, stored file and revalidation state.
class ItemIconRecords extends Table {
  TextColumn get itemId => text()();
  TextColumn get iconLink => text()();
  TextColumn get fileName => text().nullable()();
  IntColumn get byteSize => integer().withDefault(const Constant(0))();
  TextColumn get etag => text().nullable()();
  DateTimeColumn get validatedAt => dateTime().nullable()();
  DateTimeColumn get lastShownAt => dateTime()();
  DateTimeColumn get failedUntil => dateTime().nullable()();
  TextColumn get failedLink => text().nullable()();
  @override
  Set<Column> get primaryKey => {itemId};
}

/// One counted raid start; the key is the log record that announced it.
///
/// Times are integer milliseconds since the epoch so the clear watermark
/// compares at millisecond precision. `mode` is a [GameMode] name, `unknown`
/// when none was known; `file` and `entry` are enum names.
@TableIndex(name: 'raid_stat_records_mode_start', columns: {#mode, #startMs})
class RaidStatRecords extends Table {
  TextColumn get folder => text()();
  TextColumn get file => text()();
  IntColumn get offset => integer()();
  TextColumn get mode => text()();
  TextColumn get mapId => text().nullable()();
  IntColumn get startMs => integer()();
  TextColumn get entry => text()();
  @override
  Set<Column> get primaryKey => {folder, file, offset};
}

/// One counted flea-market sale; the key is the log record that announced it.
@TableIndex(name: 'flea_sale_records_mode', columns: {#mode})
class FleaSaleRecords extends Table {
  TextColumn get folder => text()();
  TextColumn get file => text()();
  IntColumn get offset => integer()();
  TextColumn get mode => text()();
  IntColumn get timeMs => integer()();
  TextColumn get itemId => text()();
  IntColumn get count => integer()();
  IntColumn get roubles => integer().nullable()();
  @override
  Set<Column> get primaryKey => {folder, file, offset};
}

/// The single row (id 0) holding when the local stats were last cleared.
class StatsMeta extends Table {
  IntColumn get id => integer()();
  IntColumn get clearedAtMs => integer().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

/// When a game mode's live-map sources were last confirmed.
@DataClassName('LiveMapSnapshotRecord')
class LiveMapSnapshots extends Table {
  IntColumn get mode => integer()();
  IntColumn get checkedAt => integer()();
  @override
  Set<Column> get primaryKey => {mode};
}

/// One exact upstream response body belonging to a live-map snapshot.
class LiveMapSources extends Table {
  IntColumn get mode => integer().references(LiveMapSnapshots, #mode)();
  TextColumn get dataset => text()();
  BlobColumn get body => blob()();
  TextColumn get etag => text().nullable()();
  TextColumn get lastModified => text().nullable()();
  @override
  Set<Column> get primaryKey => {mode, dataset};
}

/// The locally generated identity used for progress events.
@DataClassName('ProgressMetaRecord')
class ProgressMeta extends Table {
  IntColumn get id => integer()();
  TextColumn get deviceId => text()();
  @override
  Set<Column> get primaryKey => {id};
}

/// An explicitly created, mode-scoped local progress cycle.
@DataClassName('ProgressCycleRecord')
class ProgressCycles extends Table {
  TextColumn get cycleId => text()();
  TextColumn get mode => text()();
  IntColumn get createdAtMs => integer()();
  IntColumn get revision => integer().withDefault(const Constant(0))();
  @override
  Set<Column> get primaryKey => {cycleId};
  @override
  List<Set<Column>> get uniqueKeys => [
    {mode, cycleId},
  ];
}

/// Immutable progress facts, with a private sequence for history paging.
@DataClassName('ProgressEventRecord')
@TableIndex(
  name: 'progress_events_scope_sequence',
  columns: {#mode, #cycleId, #sequence},
)
@TableIndex(
  name: 'progress_events_register_order',
  columns: {
    #mode,
    #cycleId,
    #entityKind,
    #entityId,
    #field,
    #occurredAtMs,
    #sourceRank,
    #deviceId,
    #eventId,
  },
)
class ProgressEvents extends Table {
  IntColumn get sequence => integer().autoIncrement()();
  TextColumn get eventId => text().unique()();
  TextColumn get mode => text()();
  TextColumn get cycleId => text()();
  IntColumn get occurredAtMs => integer()();
  IntColumn get sourceRank => integer()();
  TextColumn get deviceId => text()();
  TextColumn get entityKind => text()();
  TextColumn get entityId => text()();
  TextColumn get field => text()();
  IntColumn get formatVersion => integer()();
  TextColumn get canonicalPayload => text()();
  TextColumn get undoOf => text().nullable()();
  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (mode, cycle_id) REFERENCES progress_cycles (mode, cycle_id)',
  ];
}

/// The event currently winning each scoped progress register.
@DataClassName('ProgressHeadRecord')
class ProgressHeads extends Table {
  TextColumn get mode => text()();
  TextColumn get cycleId => text()();
  TextColumn get entityKind => text()();
  TextColumn get entityId => text()();
  TextColumn get field => text()();
  TextColumn get eventId => text().references(ProgressEvents, #eventId)();
  @override
  Set<Column> get primaryKey => {mode, cycleId, entityKind, entityId, field};
}

/// The immutable record chosen for a task notification shared by two logs.
class ProgressTaskReceipts extends Table {
  TextColumn get folder => text()();
  TextColumn get messageId => text()();
  TextColumn get firstEventId =>
      text().unique().references(ProgressEvents, #eventId)();
  BoolColumn get isBackend => boolean()();
  IntColumn get recordOffset => integer()();

  @override
  Set<Column> get primaryKey => {folder, messageId};
}

/// A durable claim keyed by the log record that originally started a raid.
class ScreenshotCleanupClaims extends Table {
  TextColumn get folder => text()();
  TextColumn get file => text()();
  IntColumn get offset => integer()();

  @override
  Set<Column> get primaryKey => {folder, file, offset};
}

/// The settings read from the database and whether the stored record was
/// unreadable.
class StoredSettings {
  /// Creates the result of a settings read.
  const StoredSettings(this.settings, {required this.unreadable});

  /// The decoded settings, or the defaults when the record is missing or
  /// [unreadable].
  final AppSettings settings;

  /// Whether a record exists but could not be decoded.
  final bool unreadable;
}

/// Thrown when the database on disk was written by a newer Targrid version.
///
/// The file is left untouched: no migration, downgrade, reset or deletion runs.
class NewerDatabaseException implements Exception {
  /// Creates the exception for a file at schema version [onDisk] opened by a
  /// build that supports up to [supported].
  const NewerDatabaseException({required this.onDisk, required this.supported});

  /// The schema version stored in the database file.
  final int onDisk;

  /// The newest schema version this build can open.
  final int supported;

  @override
  String toString() =>
      'NewerDatabaseException: database schema $onDisk is newer than the '
      'supported $supported.';
}

@DriftDatabase(
  tables: [
    Preferences,
    PinRecords,
    ActivityRecords,
    CatalogRecords,
    ActiveCatalogs,
    ImportRecords,
    ItemIconRecords,
    RaidStatRecords,
    FleaSaleRecords,
    StatsMeta,
    LiveMapSnapshots,
    LiveMapSources,
    ProgressMeta,
    ProgressCycles,
    ProgressEvents,
    ProgressHeads,
    ProgressWipes,
    ScreenshotCleanupClaims,
    ProgressTaskReceipts,
  ],
)
class BlackgridDatabase extends _$BlackgridDatabase
    with _LocalProgressOperations, _ProgressWipeOperations
    implements
        CatalogStore,
        LocalStatsStore,
        LocalProgressStore,
        ProgressWipeStore {
  /// Opens the shared database over [executor].
  ///
  /// Optional progress clocks and identity generators support deterministic
  /// offline callers. Defaults use wall time and random UUID-v4 identities;
  /// replayed events always retain their caller-supplied identities and times.
  BlackgridDatabase(
    super.executor, {
    DateTime Function()? progressClock,
    String Function()? progressIdGenerator,
  }) {
    if (progressClock != null) _progressClock = progressClock;
    if (progressIdGenerator != null) {
      _progressIdGenerator = progressIdGenerator;
    }
  }
  factory BlackgridDatabase.open(File file) =>
      BlackgridDatabase(NativeDatabase.createInBackground(file));
  @override
  int get schemaVersion => 12;
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from > to) throw NewerDatabaseException(onDisk: from, supported: to);
      if (from < 1 || to != 12 || from >= to) {
        throw StateError('Unsupported database upgrade.');
      }
      await transaction(() async {
        if (from < 2) await m.createTable(importRecords);
        if (from < 3) await m.createTable(itemIconRecords);
        if (from < 4) {
          await m.createTable(raidStatRecords);
          await m.createTable(fleaSaleRecords);
          await m.createTable(statsMeta);
          await m.createIndex(raidStatRecordsModeStart);
          await m.createIndex(fleaSaleRecordsMode);
        }
        // Version 5 stored a normalized payload that version 6 derives from
        // the sources instead. The tables only ever held a re-downloadable
        // cache, so they are recreated rather than migrated.
        if (from < 6) {
          await customStatement('DROP TABLE IF EXISTS live_map_sources');
          await customStatement('DROP TABLE IF EXISTS live_map_snapshots');
          await m.createTable(liveMapSnapshots);
          await m.createTable(liveMapSources);
        }
        if (from < 7) {
          await m.addColumn(activityRecords, activityRecords.verdict);
        }
        if (from < 8) {
          await m.createTable(progressMeta);
          await m.createTable(progressCycles);
          await m.createTable(progressEvents);
          await m.createTable(progressHeads);
          await m.createIndex(progressEventsScopeSequence);
          await m.createIndex(progressEventsRegisterOrder);
        }
        if (from < 9) await m.createTable(progressWipes);
        if (from < 10) await m.createTable(screenshotCleanupClaims);
        if (from < 11) await m.createTable(progressTaskReceipts);
        if (from < 12) {
          await m.addColumn(catalogRecords, catalogRecords.sourceCache);
        }
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Durably claims the original raid start [id] before moving screenshots.
  ///
  /// Returns `true` only for a new claim and `false` if the claim already
  /// exists. Propagates storage failures to the caller.
  Future<bool> claimScreenshotCleanup(LogRecordId id) async {
    final inserted = await into(screenshotCleanupClaims).insertReturningOrNull(
      ScreenshotCleanupClaimsCompanion.insert(
        folder: id.folder,
        file: id.file.name,
        offset: id.offset,
      ),
      mode: InsertMode.insertOrIgnore,
    );
    return inserted != null;
  }

  String _catalogKey(GameMode mode) => 'json.tarkov.dev:${mode.name}';
  Future<String?> _loadCatalogColumn(
    GameMode mode,
    GeneratedColumn<String> column,
  ) async {
    if (mode == GameMode.unknown) return null;
    final query = selectOnly(catalogRecords)
      ..addColumns([column])
      ..join([
        innerJoin(
          activeCatalogs,
          activeCatalogs.recordId.equalsExp(catalogRecords.id) &
              activeCatalogs.cacheKey.equalsExp(catalogRecords.cacheKey),
          useColumns: false,
        ),
      ])
      ..where(activeCatalogs.cacheKey.equals(_catalogKey(mode)));
    return (await query.getSingleOrNull())?.read(column);
  }

  /// Loads the active normalized snapshot without reading its source cache.
  @override
  Future<CatalogSnapshot?> loadCatalog(GameMode mode) async {
    final payload = await _loadCatalogColumn(mode, catalogRecords.payload);
    return payload == null ? null : _decodeCatalogOffRender(payload);
  }

  @override
  Future<CatalogSources> loadCatalogSources(GameMode mode) async {
    final payload = await _loadCatalogColumn(mode, catalogRecords.sourceCache);
    return payload == null ? const {} : _decodeCatalogSourcesOffRender(payload);
  }

  @override
  Future<void> commitCatalog(
    CatalogSnapshot snapshot, {
    CatalogSources sources = const {},
  }) async {
    if (snapshot.mode == GameMode.unknown ||
        snapshot.source != 'json.tarkov.dev') {
      throw ArgumentError('Unsupported catalog authority.');
    }
    final (payload, sourceCache) = await _encodeCatalogOffRender(
      snapshot,
      sources,
    );
    final key = _catalogKey(snapshot.mode);
    await transaction(() async {
      final lookup = selectOnly(catalogRecords)
        ..addColumns([catalogRecords.id])
        ..where(
          catalogRecords.cacheKey.equals(key) &
              catalogRecords.revision.equals(snapshot.revision),
        );
      final existing = (await lookup.getSingleOrNull())?.read(
        catalogRecords.id,
      );
      final id =
          existing ??
          await into(catalogRecords).insert(
            CatalogRecordsCompanion.insert(
              cacheKey: key,
              revision: snapshot.revision,
              payload: payload,
              sourceCache: Value(sourceCache),
            ),
          );
      if (existing != null) {
        await (update(catalogRecords)..where((r) => r.id.equals(id))).write(
          CatalogRecordsCompanion(
            payload: Value(payload),
            sourceCache: Value(sourceCache),
          ),
        );
      }
      await into(activeCatalogs).insertOnConflictUpdate(
        ActiveCatalogsCompanion.insert(cacheKey: key, recordId: id),
      );
      await (delete(
        catalogRecords,
      )..where((r) => r.cacheKey.equals(key) & r.id.isNotValue(id))).go();
    });
  }

  static const _statsMetaId = 0;

  Future<int?> _clearedAtMs() async {
    final row = await (select(
      statsMeta,
    )..where((m) => m.id.equals(_statsMetaId))).getSingleOrNull();
    return row?.clearedAtMs;
  }

  @override
  Future<void> recordRaid(RaidStatRow row) => transaction(() async {
    final startMs = row.start.millisecondsSinceEpoch;
    final cleared = await _clearedAtMs();
    if (cleared != null && startMs <= cleared) return;
    final modeName = (row.mode ?? GameMode.unknown).name;
    if (row.entry == RaidEntry.reconnect) {
      final newest =
          await (select(raidStatRecords)
                ..where(
                  (r) =>
                      r.mode.equals(modeName) &
                      r.startMs.isSmallerThanValue(startMs),
                )
                ..orderBy([(r) => OrderingTerm.desc(r.startMs)])
                ..limit(1))
              .getSingleOrNull();
      final previous = newest == null
          ? null
          : RaidStatRow(
              id: LogRecordId(
                newest.folder,
                LogFile.values.byName(newest.file),
                newest.offset,
              ),
              // The query matched the candidate's stored mode, so share it:
              // `null` and `GameMode.unknown` are both stored as `unknown`.
              mode: row.mode,
              mapId: newest.mapId,
              start: DateTime.fromMillisecondsSinceEpoch(
                newest.startMs,
                isUtc: true,
              ),
              entry: RaidEntry.values.byName(newest.entry),
            );
      if (!countsReconnect(previous, row)) return;
    }
    await into(raidStatRecords).insert(
      RaidStatRecordsCompanion.insert(
        folder: row.id.folder,
        file: row.id.file.name,
        offset: row.id.offset,
        mode: modeName,
        mapId: Value(row.mapId),
        startMs: startMs,
        entry: row.entry.name,
      ),
      mode: InsertMode.insertOrIgnore,
    );
  });

  @override
  Future<void> recordSale(FleaSaleRow row) => transaction(() async {
    final timeMs = row.time.millisecondsSinceEpoch;
    final cleared = await _clearedAtMs();
    if (cleared != null && timeMs <= cleared) return;
    await into(fleaSaleRecords).insert(
      FleaSaleRecordsCompanion.insert(
        folder: row.id.folder,
        file: row.id.file.name,
        offset: row.id.offset,
        mode: (row.mode ?? GameMode.unknown).name,
        timeMs: timeMs,
        itemId: row.itemId,
        count: row.count,
        roubles: Value(row.roubles),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  });

  @override
  Future<LocalStatsTotals> readTotals(GameMode mode) async {
    final raids =
        await (selectOnly(raidStatRecords)
              ..addColumns([
                raidStatRecords.mapId,
                raidStatRecords.folder.count(),
              ])
              ..where(raidStatRecords.mode.equals(mode.name))
              ..groupBy([raidStatRecords.mapId]))
            .map(
              (r) => (
                r.read(raidStatRecords.mapId),
                r.read(raidStatRecords.folder.count())!,
              ),
            )
            .get();
    final sales = await customSelect(
      'SELECT COUNT(*) AS sales, COALESCE(SUM(count), 0) AS items, '
      'COALESCE(SUM(roubles), 0) AS roubles, '
      'COALESCE(SUM(roubles IS NULL), 0) AS not_roubles '
      'FROM flea_sale_records WHERE mode = ?',
      variables: [Variable.withString(mode.name)],
      readsFrom: {fleaSaleRecords},
    ).getSingle();
    return LocalStatsTotals(
      raidsByMap: {for (final (map, count) in raids) map: count},
      raidTotal: raids.fold(0, (sum, r) => sum + r.$2),
      sales: sales.read<int>('sales'),
      items: sales.read<int>('items'),
      roubles: sales.read<int>('roubles'),
      salesNotInRoubles: sales.read<int>('not_roubles'),
    );
  }

  @override
  Future<DateTime?> readSince() async {
    final ms = await _clearedAtMs();
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  @override
  Future<void> clear(DateTime now) => transaction(() async {
    await delete(raidStatRecords).go();
    await delete(fleaSaleRecords).go();
    await into(statsMeta).insertOnConflictUpdate(
      StatsMetaCompanion.insert(
        id: const Value(_statsMetaId),
        clearedAtMs: Value(now.millisecondsSinceEpoch),
      ),
    );
  });

  /// Reads the stored settings, or defaults when there is no record.
  ///
  /// A record that cannot be decoded, because it is damaged or was written by
  /// a newer version, gives default settings with
  /// [StoredSettings.unreadable] set. Reading never writes, so the record
  /// stays until a save replaces it. Query and open errors still throw.
  Future<StoredSettings> readSettings() async {
    final row = await (select(
      preferences,
    )..where((p) => p.id.equals(1))).getSingleOrNull();
    if (row == null) return StoredSettings(AppSettings(), unreadable: false);
    try {
      return StoredSettings(
        AppSettings.fromJson(
          Map<String, Object?>.from(jsonDecode(row.payload) as Map),
        ),
        unreadable: false,
      );
    } on Object {
      return StoredSettings(AppSettings(), unreadable: true);
    }
  }

  Future<void> saveSettings(AppSettings settings) => transaction(() async {
    await into(preferences).insertOnConflictUpdate(
      PreferencesCompanion.insert(
        id: const Value(1),
        payload: jsonEncode(settings.toJson()),
      ),
    );
  });

  /// Reads every stored pin that can be decoded and passes
  /// [CustomPin.validate].
  ///
  /// Returns the readable [pins] and the number of rows [skipped]. Skipped
  /// rows are neither deleted nor rewritten. Query errors still throw.
  Future<({List<CustomPin> pins, int skipped})> readPins() async {
    final rows = await select(pinRecords).get();
    final pins = <CustomPin>[];
    var skipped = 0;
    for (final row in rows) {
      try {
        final pin = CustomPin.fromJson(
          Map<String, Object?>.from(jsonDecode(row.payload) as Map),
        )..validate();
        pins.add(pin);
      } on Object {
        skipped++;
      }
    }
    return (pins: pins, skipped: skipped);
  }

  Future<void> savePin(CustomPin pin) => transaction(() async {
    pin.validate();
    await into(pinRecords).insertOnConflictUpdate(
      PinRecordsCompanion.insert(
        mapId: pin.mapId,
        pinId: pin.id,
        payload: jsonEncode(pin.toJson()),
      ),
    );
  });
  Future<void> removePin(CustomPin pin) => transaction(() async {
    await (delete(
      pinRecords,
    )..where((p) => p.mapId.equals(pin.mapId) & p.pinId.equals(pin.id))).go();
  });

  /// Reads the activity rows whose mode and source this version knows,
  /// newest first.
  ///
  /// Returns the readable [rows] and the number of rows [skipped]. Skipped
  /// rows are neither deleted nor rewritten. Query errors still throw.
  Future<({List<ItemActivity> rows, int skipped})> readActivity() async {
    final records =
        await (select(activityRecords)..orderBy([
              (p) => OrderingTerm.desc(p.observedAt),
              (p) => OrderingTerm.asc(p.itemId),
            ]))
            .get();
    final rows = <ItemActivity>[];
    var skipped = 0;
    for (final row in records) {
      try {
        rows.add(
          ItemActivity(
            itemId: row.itemId,
            mode: GameMode.values.byName(row.mode),
            source: ActivitySource.values.byName(row.source),
            observedAt: row.observedAt.toUtc(),
            revision: row.revision,
            verdict: activityVerdictFromName(row.verdict),
          ),
        );
      } on Object {
        skipped++;
      }
    }
    return (rows: rows, skipped: skipped);
  }

  Future<ItemActivity> recordActivity(
    String itemId,
    GameMode mode,
    DateTime time, {
    ActivitySource source = ActivitySource.manual,
    Recommendation? verdict,
  }) => transaction(() async {
    if (itemId.isEmpty || mode == GameMode.unknown) {
      throw ArgumentError('Activity requires a known identity and mode.');
    }
    final old =
        await (select(
              activityRecords,
            )..where((a) => a.itemId.equals(itemId) & a.mode.equals(mode.name)))
            .getSingleOrNull();
    final row = ItemActivity(
      itemId: itemId,
      mode: mode,
      source: source,
      observedAt: time.toUtc(),
      revision: (old?.revision ?? 0) + 1,
      verdict: verdict,
    );
    await _writeActivity(row);
    return row;
  });
  Future<void> _writeActivity(ItemActivity row) async {
    await into(activityRecords).insertOnConflictUpdate(
      ActivityRecordsCompanion.insert(
        itemId: row.itemId,
        mode: row.mode.name,
        source: row.source.name,
        observedAt: row.observedAt.toUtc(),
        revision: row.revision,
        verdict: Value(row.verdict?.name),
      ),
    );
  }

  /// Reads every cached item icon row.
  Future<List<ItemIconRecord>> readItemIcons() => select(itemIconRecords).get();

  /// Inserts [row], or fully replaces the existing row for the same item id.
  ///
  /// Columns absent from [row] take their defaults, not the old values.
  Future<void> upsertItemIcon(ItemIconRecordsCompanion row) => transaction(
    () async =>
        into(itemIconRecords).insert(row, mode: InsertMode.insertOrReplace),
  );

  /// Deletes the icon rows for [itemIds] in one transaction.
  Future<void> deleteItemIcons(Iterable<String> itemIds) {
    final ids = itemIds.toList();
    return transaction(() async {
      await (delete(itemIconRecords)..where((r) => r.itemId.isIn(ids))).go();
    });
  }

  /// Sets the last-shown time of the icon row for [itemId] to [lastShownAt].
  Future<void> touchItemIcon(String itemId, DateTime lastShownAt) =>
      transaction(() async {
        await (update(itemIconRecords)..where((r) => r.itemId.equals(itemId)))
            .write(ItemIconRecordsCompanion(lastShownAt: Value(lastShownAt)));
      });

  Future<bool> wasImported(String digest) async =>
      await (select(
        importRecords,
      )..where((r) => r.digest.equals(digest))).getSingleOrNull() !=
      null;

  /// Writes [preview] and its import record in one transaction.
  ///
  /// Throws [ImportAlreadyCommitted] when the record for the preview's digest
  /// exists. Any other failure rolls every write back.
  ///
  /// Imported preferences are merged into the settings stored at commit time,
  /// read through the tolerant [readSettings], so local inputs (folders, follow
  /// switch, live scan and scan hotkey) always keep their stored values. With
  /// [replaceExisting] off and a settings row present, nothing is written to
  /// settings. A settings save that lands between this commit and the app's
  /// reload can still overwrite the imported preferences; that is existing
  /// behaviour.
  Future<void> commitImport(
    ImportPreview preview, {
    required bool replaceExisting,
  }) => transaction(() async {
    if (await wasImported(preview.digest)) {
      throw const ImportAlreadyCommitted();
    }
    if (preview.settings case final imported?) {
      final present = await (select(
        preferences,
      )..where((p) => p.id.equals(1))).getSingleOrNull();
      if (replaceExisting || present == null) {
        final stored = await readSettings();
        await saveSettings(imported.applyTo(stored.settings));
      }
    }
    for (final pin in preview.pins) {
      pin.validate();
      final present =
          await (select(pinRecords)..where(
                (p) => p.mapId.equals(pin.mapId) & p.pinId.equals(pin.id),
              ))
              .getSingleOrNull();
      if (replaceExisting || present == null) await savePin(pin);
    }
    for (final row in preview.winningActivity) {
      final present =
          await (select(activityRecords)..where(
                (a) =>
                    a.itemId.equals(row.itemId) & a.mode.equals(row.mode.name),
              ))
              .getSingleOrNull();
      if (replaceExisting || present == null) await _writeActivity(row);
    }
    await into(importRecords).insert(
      ImportRecordsCompanion.insert(
        digest: preview.digest,
        formatVersion: preview.formatVersion,
        importedAt: DateTime.now().toUtc(),
        recordCount:
            preview.pins.length +
            preview.winningActivity.length +
            (preview.settings == null ? 0 : 1),
      ),
    );
  });
}

/// Thrown by [BlackgridDatabase.commitImport] when the same files were already
/// imported.
class ImportAlreadyCommitted implements Exception {
  /// Creates the exception.
  const ImportAlreadyCommitted();

  @override
  String toString() => 'These files were already imported.';
}

// A database method's shared async closure context can retain its unsendable
// SQLite executor. These separate top-level scopes capture only their inputs.
Future<CatalogSnapshot> _decodeCatalogOffRender(String payload) => Isolate.run(
  () => CatalogSnapshot.fromJson(
    Map<String, dynamic>.from(jsonDecode(payload) as Map),
  ),
);

Future<CatalogSources> _decodeCatalogSourcesOffRender(String payload) =>
    Isolate.run(() {
      try {
        if (jsonDecode(payload) case final Map<String, dynamic> entries) {
          return <String, CatalogSource>{
            for (final MapEntry(:key, :value) in entries.entries)
              if (value
                  case {'etag': final String etag, 'body': final String body}
                  when etag.isNotEmpty)
                key: (etag: etag, body: body),
          };
        }
      } on FormatException {
        // Invalid optional metadata cannot prevent a full refresh.
      }
      return const <String, CatalogSource>{};
    });

Future<(String, String?)> _encodeCatalogOffRender(
  CatalogSnapshot snapshot,
  CatalogSources sources,
) => Isolate.run(() {
  final sourceCache = sources.isEmpty
      ? null
      : jsonEncode({
          for (final MapEntry(:key, :value) in sources.entries)
            key: {'etag': value.etag, 'body': value.body},
        });
  return (jsonEncode(snapshot.toJson()), sourceCache);
});
