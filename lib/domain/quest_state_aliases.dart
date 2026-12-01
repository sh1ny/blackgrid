import 'dart:collection';

import 'catalog.dart';
import 'local_progress.dart';

/// The reserved namespace for quest and objective keys authored by Targrid.
const questCorrectionKeyPrefix = 'local-quest:';

/// A confirmed association between one provisional quest and its official ID.
typedef QuestStateAlias = ({
  GameMode mode,
  String provisionalId,
  String officialId,
});

/// Returns the task-state register for [id].
ProgressTarget questStateTarget(String id) => ProgressTarget(
  kind: ProgressEntityKind.task,
  id: id,
  field: ProgressField.state,
);

/// Operations on the two task-state registers that belong to one quest.
extension QuestStateAliasTargets on QuestStateAlias {
  /// Whether [target] is the task-state register of either quest identity.
  bool includes(ProgressTarget target) =>
      target.kind == ProgressEntityKind.task &&
      target.field == ProgressField.state &&
      (target.id == provisionalId || target.id == officialId);

  /// Returns the winning event from either register without altering it.
  ProgressEvent? winner(Map<ProgressTarget, ProgressEvent> raw) {
    final provisional = raw[questStateTarget(provisionalId)];
    final official = raw[questStateTarget(officialId)];
    if (provisional == null) return official;
    if (official == null || compareProgressEvents(provisional, official) > 0) {
      return provisional;
    }
    return official;
  }
}

/// The resolved identity pairs for one accepted quest catalog.
final class QuestStateAliases {
  /// An empty index, used when no quest has an accepted pair.
  const QuestStateAliases.empty() : _byId = const {};

  /// Indexes distinct, non-overlapping pairs by both of their task IDs.
  QuestStateAliases(Iterable<QuestStateAlias> pairs)
    : _byId = UnmodifiableMapView({
        for (final pair in pairs) ...{
          pair.provisionalId: pair,
          pair.officialId: pair,
        },
      });

  final Map<String, QuestStateAlias> _byId;

  /// The pair containing [id], or null if its quest was not matched.
  QuestStateAlias? forId(String id) => _byId[id];

  /// The pair associated with a task-state [target], if one exists.
  QuestStateAlias? forTarget(ProgressTarget target) =>
      target.kind == ProgressEntityKind.task &&
          target.field == ProgressField.state
      ? _byId[target.id]
      : null;

  /// Uses the official ID for matched task-state writes only.
  ProgressTarget canonicalTarget(ProgressTarget target) {
    final pair = forTarget(target);
    if (pair == null || pair.officialId == target.id) return target;
    return questStateTarget(pair.officialId);
  }

  /// Projects joined task-state winners without copying or rewriting their events.
  Map<ProgressTarget, ProgressEvent> project(
    Map<ProgressTarget, ProgressEvent> raw,
  ) {
    Map<ProgressTarget, ProgressEvent>? joined;
    for (final MapEntry(key: id, value: pair) in _byId.entries) {
      if (id != pair.provisionalId) continue;
      final provisional = questStateTarget(id);
      if (!raw.containsKey(provisional)) continue;
      joined ??= Map.of(raw);
      joined.remove(provisional);
      joined[questStateTarget(pair.officialId)] = pair.winner(raw)!;
    }
    return joined == null ? raw : UnmodifiableMapView(joined);
  }
}
