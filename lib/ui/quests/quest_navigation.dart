import 'dart:ui';

import 'quest_tree_layout.dart';

/// A key move within the graph's single tab stop.
enum QuestMove { up, down, left, right, home, end }

/// The total column order and directional neighbours of the drawn nodes.
final class QuestNavigation {
  /// Indexes the chain and standalone positions together.
  QuestNavigation(Map<String, Rect> nodes, List<QuestViewEdge> edges)
    : _nodes = nodes {
    _order = nodes.keys.toList(growable: false)
      ..sort((a, b) {
        final ra = nodes[a]!;
        final rb = nodes[b]!;
        final dx = ra.left.compareTo(rb.left);
        return dx != 0 ? dx : ra.top.compareTo(rb.top);
      });
    for (final (i, id) in _order.indexed) {
      _indices[id] = i;
      final x = nodes[id]!.left;
      if (_columns.isEmpty || nodes[_columns.last.first]!.left != x) {
        _columns.add([]);
      }
      _columnNumbers[id] = _columns.length - 1;
      _columns.last.add(id);
    }
    for (final edge in edges) {
      (_dependents[edge.from] ??= []).add(edge.to);
      (_prerequisites[edge.to] ??= []).add(edge.from);
    }
  }

  final Map<String, Rect> _nodes;
  late final List<String> _order;
  final _indices = <String, int>{};
  final _columns = <List<String>>[];
  final _columnNumbers = <String, int>{};
  final _dependents = <String, List<String>>{};
  final _prerequisites = <String, List<String>>{};

  /// The first node in column-major order, or null for an empty graph.
  String? get first => _order.firstOrNull;

  /// Finds the highest matching node, with the leftmost one breaking a tie.
  String? firstVisual(bool Function(String) matches) {
    String? first;
    Rect? best;
    for (final MapEntry(key: id, value: rect) in _nodes.entries) {
      if (!matches(id)) continue;
      if (best == null ||
          rect.top < best.top ||
          (rect.top == best.top && rect.left < best.left)) {
        first = id;
        best = rect;
      }
    }
    return first;
  }

  /// Returns the next node for [direction], or null when focus should not move.
  String? move(String id, QuestMove direction) {
    final i = _indices[id];
    if (i == null) return null;
    return switch (direction) {
      QuestMove.home => _order.first,
      QuestMove.end => _order.last,
      QuestMove.up => i == 0 ? null : _order[i - 1],
      QuestMove.down => i == _order.length - 1 ? null : _order[i + 1],
      QuestMove.left => _horizontal(id, _prerequisites[id], -1),
      QuestMove.right => _horizontal(id, _dependents[id], 1),
    };
  }

  String? _horizontal(String id, List<String>? linked, int step) {
    final column = _columnNumbers[id]! + step;
    final candidates =
        linked ??
        (column >= 0 && column < _columns.length
            ? _columns[column]
            : const <String>[]);
    final origin = _nodes[id]!.center.dy;
    String? best;
    var distance = double.infinity;
    for (final candidate in candidates) {
      final next = (_nodes[candidate]!.center.dy - origin).abs();
      if (next < distance ||
          (next == distance && _indices[candidate]! < _indices[best]!)) {
        distance = next;
        best = candidate;
      }
    }
    return best;
  }
}
