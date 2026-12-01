import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:targrid_progress/targrid_progress.dart';

import '../../support/m1_widget_harness.dart';
import '../../support/quest_shell_fixture.dart';
import '../../support/quest_test_rig.dart';
import '../../support/real_fonts.dart';
import 'quest_widget_harness.dart';

void main() {
  for (final size in [const Size(960, 720), const Size(1660, 870)]) {
    testWidgets(
      'real-font Progress layout fits at 960 and 1660 px (${size.width})',
      (tester) async {
        await tester.runAsync(loadRealFonts);
        final shell = await pumpM1(tester, size: size);
        final longName = List.filled(24, 'A trader with a long name').join(' ');
        await installQuestCatalog(
          tester,
          shell,
          questSnapshot(
            tasks: [quest('a', trader: 'trader-0', kappa: true)],
            traders: [
              for (final (id, name) in [
                ('long', longName),
                for (var i = 0; i < 18; i++) ('trader-$i', 'Trader $i'),
                ('last', 'Final trader'),
              ])
                CatalogTraderLevels(id: id, name: name, levels: [1, 2]),
            ],
          ),
        );
        await tester.tap(find.byKey(const ValueKey('nav-quests')));
        await tester.pumpAndSettle();
        final button = find.byKey(const ValueKey('quest-view-progress'));
        expect(tester.getRect(button).right, lessThan(size.width));
        await tester.tap(button);
        await tester.pumpAndSettle();

        final scroll = find.byKey(const ValueKey('quest-progress-scroll'));
        final longLabel = find.text(longName);
        final paragraph = tester.renderObject<RenderParagraph>(longLabel);
        final lineBoxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: longName.length),
        );
        expect(lineBoxes.map((box) => box.top).toSet().length, greaterThan(1));
        final row = find.byKey(const ValueKey('quest-progress-trader-long'));
        final current = find.descendant(
          of: row,
          matching: find.text('Current loyalty: Unknown'),
        );
        expect(
          tester.getRect(longLabel).bottom,
          lessThanOrEqualTo(tester.getRect(current).top),
        );
        _checkHorizontalText(tester, scroll);

        await tester.scrollUntilVisible(
          find.text('Final trader'),
          240,
          scrollable: find.descendant(
            of: scroll,
            matching: find.byType(Scrollable),
          ),
        );
        final visible = tester.getRect(scroll);
        expect(
          visible.contains(tester.getCenter(find.text('Final trader'))),
          isTrue,
        );
        _checkHorizontalText(tester, scroll);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

void _checkHorizontalText(WidgetTester tester, Finder scroll) {
  final viewport = tester.getRect(scroll);
  final texts = find.descendant(of: scroll, matching: find.byType(RichText));
  for (final paragraph in tester.renderObjectList<RenderParagraph>(texts)) {
    final left = paragraph.localToGlobal(Offset.zero).dx;
    final selection = TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    );
    for (final box in paragraph.getBoxesForSelection(selection)) {
      expect(left + box.left, greaterThanOrEqualTo(viewport.left));
      expect(left + box.right, lessThanOrEqualTo(viewport.right));
    }
  }
}
