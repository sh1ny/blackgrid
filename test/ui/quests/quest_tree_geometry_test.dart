import 'dart:math' as math;

import 'package:blackgrid/domain/catalog.dart';
import 'package:blackgrid/ui/quests/quest_canvas.dart';
import 'package:blackgrid/ui/quests/quest_tree_layout.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/m1_widget_harness.dart';
import '../../support/quest_shell_fixture.dart';
import '../../support/quest_test_rig.dart';
import '../../support/quest_tree_fixtures.dart';
import '../../support/real_fonts.dart';
import 'quest_widget_harness.dart';

const _sizes = [Size(960, 720), Size(1660, 870)];
const _modes = {
  'regular': GameMode.pvp,
  'pve': GameMode.pve,
  'pvp-season': GameMode.seasonal,
};

Future<void> _quests(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nav-quests')));
  await tester.pumpAndSettle();
}

void main() {
  late Map<String, ProgressCatalog> fixtures;
  setUpAll(() => fixtures = questTreeFixtures());

  for (final size in _sizes) {
    testWidgets('quest-tree: Every trader at both widths (${size.width})', (
      tester,
    ) async {
      await tester.runAsync(loadRealFonts);
      final h = await pumpM1(tester, size: size);
      await _quests(tester);
      final q = h.services.questTree;
      for (final entry in _modes.entries) {
        final catalog = fixtures[entry.key]!;
        await installQuestCatalog(
          tester,
          h,
          questSnapshot(
            mode: entry.value,
            tasks: catalog.tasks,
            traders: catalog.traders,
          ),
        );
        expect(q.mode, entry.value);
        expect(
          q.traders.fold(0, (total, trader) => total + trader.questCount),
          catalog.tasks.length,
        );
        for (final trader in q.traders) {
          q.switchTrader(trader.id);
          final view = q.view!;
          if (view.edges.firstOrNull case final edge?) q.selectQuest(edge.to);
          await tester.pumpAndSettle();
          _checkGeometry(
            tester,
            view,
            '${entry.value.name}, ${trader.name}, ${size.width}',
          );
          q.selectQuest(null);
        }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('quest-tree: Long quest name (${size.width})', (tester) async {
      await tester.runAsync(loadRealFonts);
      final h = await pumpM1(tester, size: size);
      const longName =
          'Carry the sealed instrument cases from the shoreline road to the forgotten repair depot';
      await installQuestCatalog(
        tester,
        h,
        questSnapshot(
          traders: traders,
          items: [marker],
          tasks: [
            quest(
              'external',
              name: 'Return the forgotten supply package',
              start: [const CatalogItemReward(itemId: 'marker', quantity: 12)],
            ),
            quest(
              'long',
              trader: 'mechanic',
              name: longName,
              prerequisites: [needs('external')],
            ),
          ],
        ),
      );
      await _quests(tester);
      final q = h.services.questTree;
      q.chooseQuest('long');
      q.chooseReward('marker');
      await tester.pumpAndSettle();
      _checkGeometry(
        tester,
        q.view!,
        'long labels on a ${size.width} wide shell',
      );
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(of: node('long'), matching: find.text(longName)),
      );
      expect(_boxes(label).map((box) => box.top.round()).toSet(), hasLength(2));
      expect(label.didExceedMaxLines, isTrue);
      expect(
        find.descendant(of: node('external'), matching: find.text('Therapist')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: node('external'), matching: find.text('×12')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

List<TextBox> _boxes(RenderParagraph paragraph) =>
    paragraph.getBoxesForSelection(
      TextSelection(
        baseOffset: 0,
        extentOffset: paragraph.text.toPlainText().length,
      ),
    );

void _checkGeometry(WidgetTester tester, QuestViewInput view, String label) {
  final painted = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is QuestGraphEdges,
  );
  final painter =
      tester.widget<CustomPaint>(painted).painter! as QuestGraphEdges;
  final origin = tester.getTopLeft(painted);
  final viewport = tester.getSize(find.byKey(const ValueKey('quest-viewport')));
  final bands = [
    for (final section in ['chains', 'grid'])
      if (find.byKey(ValueKey('quest-band-$section')).evaluate().isNotEmpty)
        tester
            .getRect(find.byKey(ValueKey('quest-band-$section')))
            .shift(-origin),
  ];
  final rects = <String, Rect>{};
  for (final element in find.byType(QuestCanvasNode).evaluate()) {
    final key = element.widget.key! as ValueKey<String>;
    final id = key.value.substring('quest-node-'.length);
    final box = element.findRenderObject()! as RenderBox;
    final bounds = box.paintBounds.shift(
      box.localToGlobal(Offset.zero) - origin,
    );
    rects[id] = bounds;
    _checkText(element, bounds, origin, '$label / $id');
  }
  expect(
    rects.keys,
    unorderedEquals([...view.localIds, ...view.externalIds]),
    reason: label,
  );

  final nodes = rects.values.toList(growable: false);
  for (var i = 0; i < nodes.length; i++) {
    final node = nodes[i];
    for (var j = i + 1; j < nodes.length; j++) {
      if (node.overlaps(nodes[j])) {
        fail('$label: node rectangles $node and ${nodes[j]} overlap');
      }
    }
    for (final band in bands) {
      if (node.overlaps(band)) {
        fail('$label: node $node intersects section heading $band');
      }
    }
  }
  final gridFinder = find.byKey(const ValueKey('quest-band-grid'));
  if (gridFinder.evaluate().isNotEmpty) {
    final top = tester.getRect(gridFinder).bottom - origin.dy;
    for (final node in nodes.where((bounds) => bounds.top >= top)) {
      if (node.left < 0 || node.right > viewport.width) {
        fail('$label: grid node $node needs horizontal scrolling');
      }
    }
  }

  for (final route in painter.routes) {
    final width = painter.strokeWidth(route.edge);
    expect(
      route.segments.first.start.dx,
      rects[route.edge.from]!.right,
      reason: label,
    );
    expect(
      route.segments.last.end.dx,
      rects[route.edge.to]!.left,
      reason: label,
    );
    expect(
      route.segments.first.start.dy,
      rects[route.edge.from]!.center.dy,
      reason: label,
    );
    expect(
      route.segments.last.end.dy,
      rects[route.edge.to]!.center.dy,
      reason: label,
    );
    for (final segment in route.segments) {
      expect(segment.start.dx, lessThan(segment.end.dx), reason: label);
      final left = segment.start.dx;
      final right = segment.end.dx;
      final strokeBounds = Rect.fromLTRB(
        left,
        math.min(segment.start.dy, segment.end.dy) - width / 2,
        right,
        math.max(segment.start.dy, segment.end.dy) + width / 2,
      );
      switch (segment) {
        case QuestCubicSegment(:final control1, :final control2):
          for (final control in [control1, control2]) {
            expect(
              control.dx,
              allOf(greaterThan(left), lessThan(right)),
              reason: label,
            );
            expect(
              control.dy,
              inInclusiveRange(strokeBounds.top, strokeBounds.bottom),
              reason: label,
            );
          }
        case QuestStraightSegment(:final slot):
          expect(segment.start, slot.centerLeft, reason: label);
          expect(segment.end, slot.centerRight, reason: label);
          expect(_inside(slot, strokeBounds), isTrue, reason: label);
          expect(nodes.any(slot.overlaps), isFalse, reason: label);
      }
      if (nodes.any(strokeBounds.overlaps)) {
        fail('$label: painted segment $strokeBounds crosses a real node');
      }
    }
    final last = route.segments.last;
    final a = route.arrow;
    expect(a.tip, last.end, reason: label);
    expect(
      a.upper.dx,
      allOf(greaterThan(last.start.dx), lessThan(a.tip.dx)),
      reason: label,
    );
    expect(a.lower.dx, a.upper.dx, reason: label);
    expect(a.tip.dx - a.upper.dx, 6, reason: label);
    final triangleBounds = Rect.fromLTRB(
      a.upper.dx,
      a.upper.dy,
      a.tip.dx,
      a.lower.dy,
    );
    if (nodes.any(triangleBounds.overlaps)) {
      fail('$label: arrowhead $triangleBounds crosses a real node');
    }
  }
}

void _checkText(Element element, Rect node, Offset origin, String reason) {
  if (element case RenderObjectElement(
    renderObject: final RenderParagraph paragraph,
  )) {
    final offset = paragraph.localToGlobal(Offset.zero) - origin;
    expect(
      _inside(node, paragraph.paintBounds.shift(offset)),
      isTrue,
      reason: reason,
    );
    for (final box in _boxes(paragraph)) {
      expect(_inside(node, box.toRect().shift(offset)), isTrue, reason: reason);
    }
  }
  element.visitChildren((child) => _checkText(child, node, origin, reason));
}

bool _inside(Rect outer, Rect inner) =>
    inner.left >= outer.left &&
    inner.right <= outer.right &&
    inner.top >= outer.top &&
    inner.bottom <= outer.bottom;
