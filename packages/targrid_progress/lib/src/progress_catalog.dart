/// Immutable task, trader and hideout catalog models and their stored JSON.
library;

part 'progress_catalog_tasks.dart';
part 'progress_catalog_facts.dart';
part 'progress_catalog_hideout.dart';
part 'progress_catalog_other_requirements.dart';

/// The faction restriction on a task.
enum TaskFaction {
  /// Any faction may undertake the task.
  any,

  /// Only BEAR may undertake the task.
  bear,

  /// Only USEC may undertake the task.
  usec,

  /// The restriction is unknown.
  unknown,
}

/// A task status accepted by a requirement.
enum TaskStatus {
  /// The task is complete.
  complete,

  /// The task is active.
  active,

  /// The task has failed.
  failed,

  /// The status is unknown.
  unknown,
}

/// The kind of trader requirement.
enum TraderRequirementType {
  /// A trader loyalty level.
  level,

  /// A trader reputation value.
  reputation,

  /// An unknown requirement type.
  unknown,
}

/// A numeric comparison used by a requirement.
enum Comparison {
  /// Greater than or equal to the target.
  atLeast,

  /// Greater than the target.
  greaterThan,

  /// Less than or equal to the target.
  atMost,

  /// Less than the target.
  lessThan,

  /// Equal to the target.
  equal,

  /// An unknown comparison.
  unknown,
}

/// A task objective or fail-condition type.
enum ObjectiveType {
  /// Build a weapon.
  buildWeapon,

  /// Complete a dialogue.
  dialogue,

  /// Earn experience.
  experience,

  /// Extract from a raid.
  extract,

  /// Find an item.
  findItem,

  /// Find a quest item.
  findQuestItem,

  /// Hand over an item.
  giveItem,

  /// Hand over a quest item.
  giveQuestItem,

  /// Meet a global variable condition.
  globalVariable,

  /// Mark a target.
  mark,

  /// Plant an item.
  plantItem,

  /// Plant a quest item.
  plantQuestItem,

  /// Sell an item.
  sellItem,

  /// Shoot a target.
  shoot,

  /// Reach a skill target.
  skill,

  /// Meet a task status condition.
  taskStatus,

  /// Reach a trader level.
  traderLevel,

  /// Reach a trader standing.
  traderStanding,

  /// Use an item.
  useItem,

  /// Visit a location.
  visit,

  /// An unrecognized objective type.
  unknown,
}

/// Catalog requirements for a loyalty level, not the player's progress.
///
/// Each null field is unknown. A commerce value of zero means no requirement.
typedef TraderLevelRequirements = ({
  int? playerLevel,
  double? standing,
  int? commerce,
});

/// A trader and its available loyalty levels.
final class CatalogTraderLevels {
  /// Creates a trader, copying its known levels and requirements.
  CatalogTraderLevels({
    required this.id,
    required this.name,
    this.normalizedName,
    Iterable<int>? levels,
    Map<int, TraderLevelRequirements> levelRequirements = const {},
  }) : levels = _freeze(levels),
       levelRequirements = levelRequirements.isEmpty
           ? const {}
           : Map.unmodifiable(levelRequirements);

  /// Restores a trader from stored JSON.
  factory CatalogTraderLevels.fromJson(Map<String, Object?> json) {
    final levels = _optionalList(json['levels'], _required<int>);
    return CatalogTraderLevels(
      id: _required(json['id']),
      name: _required(json['name']),
      normalizedName: _optional(json['normalizedName']),
      levels: levels,
      levelRequirements: _storedTraderRequirements(
        json['levelRequirements'],
        levels,
      ),
    );
  }

  /// The trader ID.
  final String id;

  /// The English display name.
  final String name;

  /// The normalized source name, if known.
  final String? normalizedName;

  /// The ascending loyalty level numbers, or null when unknown.
  final List<int>? levels;

  /// Requirements keyed by listed level; a missing row has only unknowns.
  final Map<int, TraderLevelRequirements> levelRequirements;

  /// Encodes the trader and its loyalty levels.
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'normalizedName': normalizedName,
    'levels': levels,
    if (levelRequirements.isNotEmpty)
      'levelRequirements': {
        for (final MapEntry(key: level, value: facts)
            in levelRequirements.entries)
          '$level': {
            'playerLevel': ?facts.playerLevel,
            'standing': ?facts.standing,
            'commerce': ?facts.commerce,
          },
      },
  };
}

Map<int, TraderLevelRequirements> _storedTraderRequirements(
  Object? raw,
  Iterable<int>? levels,
) {
  if (raw == null) return const {};
  final requirements = <int, TraderLevelRequirements>{};
  for (final MapEntry(:key, :value) in _object(raw).entries) {
    final level = int.tryParse(key);
    if (level == null || '$level' != key || levels?.contains(level) != true) {
      throw const FormatException('Trader requirements need a listed level');
    }
    final row = _object(value);
    final playerLevel = _optional<int>(row['playerLevel']);
    final standing = _optional<num>(row['standing']);
    final commerce = _optional<int>(row['commerce']);
    if ((playerLevel != null && playerLevel < 0) ||
        (standing != null && !standing.isFinite) ||
        (commerce != null && commerce < 0)) {
      throw const FormatException('Invalid stored trader requirements');
    }
    requirements[level] = (
      playerLevel: playerLevel,
      standing: standing?.toDouble(),
      commerce: commerce,
    );
  }
  return requirements;
}

/// A mode's immutable tasks, hideout stations and optional traders.
///
/// Indexes and shared objective flags are derived on construction and are not
/// part of the stored representation.
final class ProgressCatalog {
  /// Creates a catalog and derives its indexes and shared objective flags.
  factory ProgressCatalog({
    required Iterable<CatalogTask> tasks,
    required Iterable<HideoutStation> stations,
    Iterable<CatalogTraderLevels>? traders,
  }) {
    final inputTasks = List<CatalogTask>.unmodifiable(tasks);
    final owners = <String, String>{};
    final shared = <String>{};
    for (final task in inputTasks) {
      for (final objective in task.objectives) {
        final owner = owners.putIfAbsent(objective.id, () => task.id);
        if (owner != task.id) shared.add(objective.id);
      }
    }
    List<CatalogTask>? changedTasks;
    final taskIndex = <String, CatalogTask>{};
    var hasLightkeeperRequirements = false;
    for (var i = 0; i < inputTasks.length; i++) {
      final task = inputTasks[i];
      if (task.lightkeeperRequired == true) hasLightkeeperRequirements = true;
      final resolved = task._withSharedObjectives(shared);
      if (!identical(task, resolved)) {
        changedTasks ??= List<CatalogTask>.of(inputTasks);
        changedTasks[i] = resolved;
      }
      taskIndex[resolved.id] = resolved;
    }
    final stationList = List<HideoutStation>.unmodifiable(stations);
    return ProgressCatalog._(
      changedTasks == null
          ? inputTasks
          : List<CatalogTask>.unmodifiable(changedTasks),
      stationList,
      _freeze(traders),
      Map<String, CatalogTask>.unmodifiable(taskIndex),
      Map<String, HideoutStation>.unmodifiable({
        for (final station in stationList) station.id: station,
      }),
      Set<String>.unmodifiable(shared),
      hasLightkeeperRequirements,
    );
  }

  ProgressCatalog._(
    this.tasks,
    this.stations,
    this.traders,
    this.tasksById,
    this.stationsById,
    this.sharedObjectiveIds,
    this.hasLightkeeperRequirements,
  );

  /// Restores a version-one stored catalog, rejecting malformed fields.
  factory ProgressCatalog.fromJson(Map<String, Object?> json) {
    final version = json['formatVersion'];
    if (version is! int || version != 1) {
      throw const FormatException(
        'Unsupported progress catalog format version',
      );
    }
    return ProgressCatalog(
      tasks: _requiredList(
        json['tasks'],
        (v) => CatalogTask.fromJson(_object(v)),
      ),
      stations: _requiredList(
        json['stations'],
        (v) => HideoutStation.fromJson(_object(v)),
      ),
      traders: _optionalList(
        json['traders'],
        (v) => CatalogTraderLevels.fromJson(_object(v)),
      ),
    );
  }

  /// The tasks in source order.
  final List<CatalogTask> tasks;

  /// The hideout stations in source order.
  final List<HideoutStation> stations;

  /// The traders in source order, or null when not available.
  final List<CatalogTraderLevels>? traders;

  /// Tasks indexed by their IDs.
  final Map<String, CatalogTask> tasksById;

  /// Stations indexed by their IDs.
  final Map<String, HideoutStation> stationsById;

  /// Objective IDs appearing under more than one task.
  final Set<String> sharedObjectiveIds;

  /// Whether any quest is flagged as required for Lightkeeper.
  ///
  /// An affirmative flag does not certify that the catalog has the full chain.
  final bool hasLightkeeperRequirements;

  /// Encodes the versioned catalog without derived indexes or flags.
  Map<String, Object?> toJson() => {
    'formatVersion': 1,
    'tasks': tasks.map((task) => task.toJson()).toList(),
    'stations': stations.map((station) => station.toJson()).toList(),
    if (traders != null)
      'traders': traders!.map((trader) => trader.toJson()).toList(),
  };
}

Map<String, Object?> _object(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('Expected an object');
  }
  return value;
}

T _required<T>(Object? value) {
  if (value is! T) throw FormatException('Expected $T');
  return value;
}

T? _optional<T>(Object? value) {
  if (value == null) return null;
  return _required<T>(value);
}

Iterable<T> _requiredList<T>(Object? value, T Function(Object?) decode) {
  if (value is! List<Object?>) throw const FormatException('Expected a list');
  return value.map(decode);
}

Iterable<T>? _optionalList<T>(Object? value, T Function(Object?) decode) =>
    value == null ? null : _requiredList(value, decode);

List<T>? _freeze<T>(Iterable<T>? value) =>
    value == null ? null : List<T>.unmodifiable(value);

T _enumValue<T extends Enum>(Object? value, List<T> values) {
  final name = _required<String>(value);
  for (final entry in values) {
    if (entry.name == name) return entry;
  }
  throw FormatException('Unknown enum value: $name');
}

Iterable<String>? _strings(Object? value) =>
    _optionalList(value, _required<String>);

Iterable<TaskStatus>? _statuses(Object? value) =>
    _optionalList(value, (v) => _enumValue(v, TaskStatus.values));

List<String>? _statusNames(List<TaskStatus>? statuses) =>
    statuses?.map((status) => status.name).toList();
