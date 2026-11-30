import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:blackgrid_progress/blackgrid_progress.dart';

const _pad = 16.0;
const _gutter = 64.0;
const _sectionHeight = 28.0;
const _chainGap = 28.0;
const _rowGap = 12.0;
const _gridGap = 12.0;
const _segmentCap = 2000;

/// The normalized local quests, external prerequisites and links of one view.
final class QuestViewInput {
  QuestViewInput._(
    this.localIds,
    this.externalIds,
    this.edges,
    this._orderedIds,
    this._local,
    this._external,
  );

  /// Merges one listed trader group or all raw groups belonging to Other.
  ///
  /// [catalogOrder] gives the position of every quest in the catalog.
  factory QuestViewInput.fromTraderGroups(
    Iterable<TraderQuestGraph> groups, {
    required Map<String, int> catalogOrder,
  }) {
    final local = <String>{};
    final external = <String>{};
    final pairs = <(String, String), List<List<TaskStatus>?>>{};
    for (final group in groups) {
      for (final quest in group.localTasks) {
        local.add(quest.id);
      }
      for (final quest in group.externalPrerequisites) {
        external.add(quest.id);
      }
      for (final edge in group.edges) {
        final pair = (edge.requirement.taskId, edge.dependentTaskId);
        (pairs[pair] ??= []).add(edge.requirement.statuses);
      }
    }
    external.removeAll(local);
    final order = [...local, ...external]
      ..sort((a, b) => catalogOrder[a]!.compareTo(catalogOrder[b]!));
    return QuestViewInput._(
      List.unmodifiable(order.where(local.contains)),
      List.unmodifiable(order.where(external.contains)),
      UnmodifiableListView([
        for (final MapEntry(key: (from, to), value: rows) in pairs.entries)
          QuestViewEdge._(from, to, UnmodifiableListView(rows)),
      ]),
      order,
      local,
      external,
    );
  }

  /// The view's own quests, in catalog order.
  final List<String> localIds;

  /// The prerequisites from other views, in catalog order.
  final List<String> externalIds;

  /// The distinct ordered pairs of prerequisite and dependent.
  final List<QuestViewEdge> edges;

  final List<String> _orderedIds;
  final Set<String> _local;
  final Set<String> _external;

  /// Whether [id] is drawn in the view as a local or external node.
  bool contains(String id) => _local.contains(id) || _external.contains(id);

  /// Whether [id] belongs to a different view.
  bool isExternal(String id) => _external.contains(id);
}

/// A drawn prerequisite pair, with all of its original status rows.
final class QuestViewEdge {
  QuestViewEdge._(this.from, this.to, this.statusRows)
    : dashed = statusRows.every(_dashedRow);

  /// The prerequisite quest.
  final String from;

  /// The quest that needs the prerequisite.
  final String to;

  /// The accepted statuses from each row, retaining unknown lists.
  final List<List<TaskStatus>?> statusRows;

  /// Whether every row accepts a known status but never finished.
  final bool dashed;
}

bool _dashedRow(List<TaskStatus>? statuses) {
  if (statuses == null) return false;
  var known = false;
  for (final status in statuses) {
    if (status == TaskStatus.complete) return false;
    if (status != TaskStatus.unknown) known = true;
  }
  return known;
}

/// A portion of one edge, either in a gutter or across an unused slot.
sealed class QuestEdgeSegment {
  const QuestEdgeSegment._(this.start, this.end);

  /// The start of this segment.
  final Offset start;

  /// The end of this segment.
  final Offset end;
}

/// A cubic with both control points inside the same column gutter.
final class QuestCubicSegment extends QuestEdgeSegment {
  const QuestCubicSegment._(
    Offset start,
    this.control1,
    this.control2,
    Offset end,
  ) : super._(start, end);

  /// The control point near the starting column.
  final Offset control1;

  /// The control point near the ending column.
  final Offset control2;
}

/// A horizontal link segment through a reserved empty slot.
final class QuestStraightSegment extends QuestEdgeSegment {
  QuestStraightSegment._(this.slot)
    : super._(slot.centerLeft, slot.centerRight);

  /// The unused node-sized space the segment crosses.
  final Rect slot;
}

/// The complete route of one merged prerequisite edge.
final class QuestRoutedEdge {
  QuestRoutedEdge._(this.edge, this.segments, Offset tip)
    : arrow = (
        tip: tip,
        upper: tip - const Offset(6, 3.5),
        lower: tip - const Offset(6, -3.5),
      );

  /// The prerequisite pair and its drawing style.
  final QuestViewEdge edge;

  /// Cubics and slot crossings in source-to-target order.
  final List<QuestEdgeSegment> segments;

  /// The triangle wholly inside the final gutter.
  final ({Offset tip, Offset upper, Offset lower}) arrow;
}

/// Width-independent chain geometry and the remaining grid input.
final class QuestChainLayout {
  const QuestChainLayout._({
    this.nodes = const {},
    this.edges = const [],
    this.band,
    this.size = Size.zero,
    required this.gridIds,
    this.gridTop = _pad,
    this.gutterCrossings = 0,
    this.dummyCount = 0,
    this.chainQuestCount = 0,
    this.largestChainSize = 0,
  });

  /// The real quest rectangles in the chain section.
  final Map<String, Rect> nodes;

  /// All drawn prerequisite edges.
  final List<QuestRoutedEdge> edges;

  /// The space reserved for the Chains heading, if chains are drawn.
  final Rect? band;

  /// The chain section's canvas size, with padding.
  final Size size;

  /// The standalone or fallback grid's quests in drawing order.
  final List<String> gridIds;

  /// The vertical position of the grid's section heading.
  final double gridTop;

  /// The number of gutters all links would cross, before fallback.
  final int gutterCrossings;

  /// The number of allocated pass-through slots.
  final int dummyCount;

  /// The number of local quests in the drawn chains.
  final int chainQuestCount;

  /// The size of the first drawn chain, including external prerequisites.
  final int largestChainSize;

  /// Whether the view exceeded the link budget and uses only the grid.
  bool get linksOmitted => gutterCrossings > _segmentCap;
}

/// Lays out the chains of a trader view deterministically for equal inputs.
///
/// The layout is a pure function of [view] and [node]. It does not read the
/// pane width, progress or selection.
QuestChainLayout layoutTraderQuests(QuestViewInput view, {required Size node}) {
  if (view.edges.isEmpty) return QuestChainLayout._(gridIds: view.localIds);

  final vertices = {
    for (final (i, id) in view._orderedIds.indexed) id: _Vertex(id, i),
  };
  for (final edge in view.edges) {
    final to = vertices[edge.to]!;
    to.incoming.add(_Link(edge, vertices[edge.from]!, to));
  }
  // Traversing destinations in catalog order also orders the outgoing links.
  for (final vertex in vertices.values) {
    for (final link in vertex.incoming) {
      link.from.outgoing.add(link);
      link.from.join(vertex);
    }
  }
  _layer(vertices.values);

  var crossings = 0;
  for (final vertex in vertices.values) {
    for (final link in vertex.outgoing) {
      crossings += link.to.layer - vertex.layer;
    }
  }
  if (crossings > _segmentCap) {
    return QuestChainLayout._(
      gutterCrossings: crossings,
      gridIds: List.unmodifiable([...view.localIds, ...view.externalIds]),
    );
  }

  final standalone = <String>[];
  final byRoot = <_Vertex, List<_Vertex>>{};
  for (final vertex in vertices.values) {
    if (vertex.incoming.isEmpty && vertex.outgoing.isEmpty) {
      standalone.add(vertex.id);
    } else {
      (byRoot[vertex.root] ??= []).add(vertex);
    }
  }
  final components = byRoot.values.toList()
    ..sort((a, b) {
      final bySize = b.length.compareTo(a.length);
      return bySize == 0 ? a.first.order.compareTo(b.first.order) : bySize;
    });

  final rectangles = <String, Rect>{};
  final routes = <QuestRoutedEdge>[];
  final scratchSlots = <_Slot>[];
  final scratchRows = <int>[];
  var width = 0.0;
  var bottom = _pad + _sectionHeight - _chainGap;
  for (final component in components) {
    final top = bottom + _chainGap;
    final ordered = _depthFirst(component);
    var lastLayer = 0;
    for (final vertex in ordered) {
      lastLayer = math.max(lastLayer, vertex.layer);
    }
    final columns = List.generate(lastLayer + 1, (_) => <_Slot>[]);
    for (final vertex in ordered) {
      vertex.slot = _Slot();
      columns[vertex.layer].add(vertex.slot);
    }
    for (final vertex in ordered) {
      for (final link in vertex.outgoing) {
        _reserveSlots(link, columns);
      }
    }
    _orderColumns(columns, scratchSlots);
    _assignRows(columns, scratchRows);

    for (final (index, column) in columns.indexed) {
      final x = _pad + index * (node.width + _gutter);
      for (final slot in column) {
        slot.rect = Rect.fromLTWH(
          x,
          top + slot.row * (node.height + _rowGap),
          node.width,
          node.height,
        );
      }
      if (column.isNotEmpty) bottom = math.max(bottom, column.last.rect.bottom);
    }
    width = math.max(
      width,
      2 * _pad + (lastLayer + 1) * node.width + lastLayer * _gutter,
    );
    for (final vertex in ordered) {
      rectangles[vertex.id] = vertex.slot.rect;
      for (final link in vertex.outgoing) {
        routes.add(_route(link));
      }
    }
  }
  return QuestChainLayout._(
    nodes: UnmodifiableMapView(rectangles),
    edges: UnmodifiableListView(routes),
    band: Rect.fromLTWH(_pad, _pad, width - 2 * _pad, _sectionHeight),
    size: Size(width, bottom + _pad),
    gridIds: UnmodifiableListView(standalone),
    gridTop: bottom + _chainGap,
    gutterCrossings: crossings,
    dummyCount: crossings - routes.length,
    chainQuestCount: view.localIds.length - standalone.length,
    largestChainSize: components.first.length,
  );
}

/// Pane-width-dependent grid geometry for standalone or fallback nodes.
final class QuestStandaloneLayout {
  const QuestStandaloneLayout._(this.nodes, this.band, this.size);

  /// The grid's real quest rectangles in row-major order.
  final Map<String, Rect> nodes;

  /// The space reserved for the grid heading, if the grid has nodes.
  final Rect? band;

  /// The extent of the grid canvas including padding and its top offset.
  final Size size;
}

/// Lays out a standalone grid from its IDs, node size, pane width and top.
///
/// This pure function is the only layout work a pane-width change repeats.
QuestStandaloneLayout layoutStandaloneGrid(
  List<String> ids, {
  required Size node,
  required double paneWidth,
  required double top,
}) {
  if (ids.isEmpty) return const QuestStandaloneLayout._({}, null, Size.zero);
  final columns = math.max(
    1,
    ((paneWidth - 2 * _pad + _gridGap) / (node.width + _gridGap)).floor(),
  );
  final usedColumns = math.min(columns, ids.length);
  final width = usedColumns * (node.width + _gridGap) - _gridGap;
  final nodes = <String, Rect>{};
  for (final (i, id) in ids.indexed) {
    nodes[id] = Rect.fromLTWH(
      _pad + (i % columns) * (node.width + _gridGap),
      top + _sectionHeight + (i ~/ columns) * (node.height + _gridGap),
      node.width,
      node.height,
    );
  }
  final height =
      top +
      _sectionHeight +
      ((ids.length - 1) ~/ columns) * (node.height + _gridGap) +
      node.height +
      _pad;
  return QuestStandaloneLayout._(
    UnmodifiableMapView(nodes),
    Rect.fromLTWH(_pad, top, width, _sectionHeight),
    Size(width + 2 * _pad, height),
  );
}

final class _Vertex {
  _Vertex(this.id, this.order);

  final String id;
  final int order;
  final incoming = <_Link>[];
  final outgoing = <_Link>[];
  _Vertex? _parent;
  var _size = 1;
  var remaining = 0;
  var layer = 0;
  var visited = false;
  late _Slot slot;

  _Vertex get root {
    var root = this;
    for (var parent = root._parent; parent != null; parent = root._parent) {
      root = parent;
    }
    var cursor = this;
    for (var parent = cursor._parent; parent != null; parent = cursor._parent) {
      cursor._parent = root;
      cursor = parent;
    }
    return root;
  }

  void join(_Vertex other) {
    final a = root;
    final b = other.root;
    if (identical(a, b)) return;
    final (large, small) = a._size >= b._size ? (a, b) : (b, a);
    small._parent = large;
    large._size += small._size;
  }
}

final class _Link {
  _Link(this.edge, this.from, this.to);

  final QuestViewEdge edge;
  final _Vertex from;
  final _Vertex to;
  List<_Slot> dummies = const [];
}

void _layer(Iterable<_Vertex> vertices) {
  final ready = <_Vertex>[];
  for (final vertex in vertices) {
    vertex.remaining = vertex.incoming.length;
    if (vertex.remaining == 0) ready.add(vertex);
  }
  final sources = ready.length;
  for (var i = 0; i < ready.length; i++) {
    final vertex = ready[i];
    for (final link in vertex.outgoing) {
      final dependent = link.to;
      dependent.layer = math.max(dependent.layer, vertex.layer + 1);
      if (--dependent.remaining == 0) ready.add(dependent);
    }
  }
  for (var i = 0; i < sources; i++) {
    final vertex = ready[i];
    if (vertex.outgoing.isEmpty) continue;
    var nearest = vertex.outgoing.first.to.layer;
    for (final link in vertex.outgoing.skip(1)) {
      nearest = math.min(nearest, link.to.layer);
    }
    vertex.layer = nearest - 1;
  }
}

List<_Vertex> _depthFirst(List<_Vertex> component) {
  final ordered = <_Vertex>[];
  final work = <_Vertex>[];
  for (final root in component) {
    if (root.incoming.isNotEmpty) continue;
    work.add(root);
    while (work.isNotEmpty) {
      final vertex = work.removeLast();
      if (vertex.visited) continue;
      vertex.visited = true;
      ordered.add(vertex);
      final links = vertex.outgoing;
      for (var i = links.length - 1; i >= 0; i--) {
        if (!links[i].to.visited) work.add(links[i].to);
      }
    }
  }
  return ordered;
}

final class _Slot {
  final before = <_Slot>[];
  final after = <_Slot>[];
  var index = 0;
  var row = 0;
  var mean = 0.0;
  bool movable = false;
  late Rect rect;

  void connectsTo(_Slot next) {
    after.add(next);
    next.before.add(this);
  }
}

void _reserveSlots(_Link link, List<List<_Slot>> columns) {
  var previous = link.from.slot;
  final first = link.from.layer + 1;
  final last = link.to.layer;
  if (first < last) {
    final dummies = <_Slot>[];
    for (var layer = first; layer < last; layer++) {
      final slot = _Slot();
      dummies.add(slot);
      columns[layer].add(slot);
      previous.connectsTo(slot);
      previous = slot;
    }
    link.dummies = dummies;
  }
  previous.connectsTo(link.to.slot);
}

void _orderColumns(List<List<_Slot>> columns, List<_Slot> scratch) {
  for (final column in columns) {
    for (var i = 0; i < column.length; i++) {
      column[i].index = i;
    }
  }
  for (var sweep = 0; sweep < 8; sweep++) {
    final down = sweep.isEven;
    for (var step = 1; step < columns.length; step++) {
      final column = columns[down ? step : columns.length - 1 - step];
      scratch.clear();
      for (final slot in column) {
        final neighbors = down ? slot.before : slot.after;
        slot.movable = neighbors.isNotEmpty;
        if (neighbors.isEmpty) continue;
        var sum = 0;
        for (final neighbor in neighbors) {
          sum += neighbor.index;
        }
        slot.mean = sum / neighbors.length;
        scratch.add(slot);
      }
      scratch.sort((a, b) {
        final byMean = a.mean.compareTo(b.mean);
        return byMean == 0 ? a.index.compareTo(b.index) : byMean;
      });
      var next = 0;
      for (var i = 0; i < column.length; i++) {
        if (column[i].movable) column[i] = scratch[next++]..index = i;
      }
    }
  }
}

void _assignRows(List<List<_Slot>> columns, List<int> scratch) {
  for (final column in columns) {
    for (final slot in column) {
      slot.row = slot.index;
    }
  }
  for (var pass = 0; pass < 2; pass++) {
    for (final column in columns) {
      var next = 0;
      for (final slot in column) {
        slot.row = math.max(next, _medianRow(slot.before, scratch) ?? slot.row);
        next = slot.row + 1;
      }
    }
    for (var i = columns.length - 1; i >= 0; i--) {
      var next = 0;
      for (final slot in columns[i]) {
        final median = slot.before.isEmpty
            ? _medianRow(slot.after, scratch)
            : null;
        slot.row = math.max(next, median ?? slot.row);
        next = slot.row + 1;
      }
    }
  }
}

int? _medianRow(List<_Slot> slots, List<int> scratch) {
  if (slots.length < 2) return slots.isEmpty ? null : slots.first.row;
  scratch.clear();
  for (final slot in slots) {
    scratch.add(slot.row);
  }
  scratch.sort();
  return scratch[(scratch.length - 1) ~/ 2];
}

QuestRoutedEdge _route(_Link link) {
  final segments = <QuestEdgeSegment>[];
  var start = link.from.slot.rect.centerRight;
  const handle = Offset(_gutter / 2, 0);
  for (final slot in link.dummies) {
    final crossing = QuestStraightSegment._(slot.rect);
    segments.add(
      QuestCubicSegment._(
        start,
        start + handle,
        crossing.start - handle,
        crossing.start,
      ),
    );
    segments.add(crossing);
    start = crossing.end;
  }
  final end = link.to.slot.rect.centerLeft;
  segments.add(QuestCubicSegment._(start, start + handle, end - handle, end));
  return QuestRoutedEdge._(link.edge, UnmodifiableListView(segments), end);
}
