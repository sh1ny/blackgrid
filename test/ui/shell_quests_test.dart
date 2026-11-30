import 'package:blackgrid/domain/catalog.dart';
import 'package:blackgrid/domain/inspection_context.dart';
import 'package:blackgrid/ui/map_inspector.dart';
import 'package:blackgrid/ui/quests/quest_inspector.dart';
import 'package:blackgrid/ui/quests/quests_screen.dart';
import 'package:blackgrid/ui/scanner_inspector.dart';
import 'package:blackgrid/ui/settings/settings_page.dart';
import 'package:blackgrid/ui/settings/settings_section.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/m1_harness.dart';
import '../support/m1_widget_harness.dart';
import '../support/quest_shell_fixture.dart';
import '../support/quest_test_rig.dart';
import 'quests/quest_widget_harness.dart';

Finder _key(String name) => find.byKey(ValueKey(name));
Finder get _inspector => _key('shell-inspector');
Finder get _search => _key('quest-search');
const _compact = Size(960, 720);
const _wide = Size(1660, 870);

Future<M1Harness> _mount(
  WidgetTester tester, {
  Size size = _wide,
  int parts = 13,
}) async {
  final h = await pumpM1(tester, size: size);
  await installQuestCatalog(
    tester,
    h,
    questSnapshot(
      traders: traders,
      tasks: [
        quest('q', name: 'Debut'),
        for (var i = 1; i <= parts; i++)
          quest(
            'gs$i',
            trader: 'mechanic',
            name: 'Gunsmith Part $i',
            prerequisites: [if (i > 1) needs('gs${i - 1}')],
          ),
      ],
    ),
  );
  return h;
}

Future<void> _nav(WidgetTester tester, String area) async {
  await tester.tap(_key('nav-$area'));
  await tester.pumpAndSettle();
}

Future<void> _ctrlF(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in [_compact, _wide]) {
    testWidgets(
      'workspace-shell: Three segments at 960 pixels (${size.width})',
      (tester) async {
        await pumpM1(tester, size: size);
        final bar = _key('shell-top-bar');
        final switcher = find.descendant(
          of: bar,
          matching: find.byType(SegmentedButton<int>),
        );
        expect(
          tester
              .widget<SegmentedButton<int>>(switcher)
              .segments
              .map((part) => (part.label! as Text).data),
          ['Map', 'Scanner', 'Quests'],
        );
        expect(
          tester
              .widget<SegmentedButton<int>>(switcher)
              .segments
              .every((part) => part.icon is Icon),
          isTrue,
        );
        final bounds = tester.getRect(bar);
        for (final area in ['map', 'scanner', 'quests']) {
          expect(
            tester.getRect(_key('nav-$area')).right,
            lessThanOrEqualTo(bounds.right),
          );
        }
        for (final tool in ['Stats', 'Import', 'Settings']) {
          expect(find.byTooltip(tool).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('workspace-shell: Areas stay mounted', (tester) async {
    final h = await _mount(tester);
    await tester.runAsync(() => h.services.settings.setMap('woods'));
    await tester.pumpAndSettle();
    expect(h.services.maps.selectedMapId, 'woods');
    final map = _key('native-map-viewport');
    final before = h.services.maps.transform;
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(map),
        scrollDelta: const Offset(0, -40),
      ),
    );
    await tester.pumpAndSettle();
    final zoomed = h.services.maps.transform;
    expect(zoomed, isNot(before));
    await _nav(tester, 'quests');
    h.services.questTree.chooseQuest('gs13');
    await tester.pumpAndSettle();
    final selected = node('gs13');
    expect(selected.hitTestable(), findsOneWidget);
    final position = tester.getTopLeft(selected);
    final questState = tester.state(find.byType(QuestsScreen));
    await _nav(tester, 'map');
    expect(h.services.maps.selectedMapId, 'woods');
    expect(h.services.maps.transform, zoomed);
    await _nav(tester, 'scanner');
    expect(find.byType(ScannerInspector), findsOneWidget);
    await _nav(tester, 'quests');
    expect(tester.state(find.byType(QuestsScreen)), same(questState));
    expect(h.services.questTree.selectedId, 'gs13');
    expect(tester.getTopLeft(selected), position);
  });

  testWidgets('workspace-shell: Quests inspector follows the selection', (
    tester,
  ) async {
    await _mount(tester);
    expect(find.byType(MapInspector), findsOneWidget);
    await _nav(tester, 'scanner');
    expect(find.byType(ScannerInspector), findsOneWidget);
    await _nav(tester, 'quests');
    expect(find.byType(QuestInspector), findsOneWidget);
    await clickNode(tester, node('q'));
    expect(
      find.descendant(of: _inspector, matching: find.text('Debut')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _inspector, matching: find.text('Unlock path')),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _inspector, matching: find.text('No quest selected')),
      findsOneWidget,
    );
    expect(find.byType(MapInspector), findsNothing);
    expect(find.byType(ScannerInspector), findsNothing);
  });

  testWidgets('quest-tree: Picking by keyboard at 960 pixels', (tester) async {
    final h = await pumpM1(tester, size: _compact);
    const prefix = 'Search fixture';
    await installQuestCatalog(
      tester,
      h,
      questSnapshot(
        items: [
          for (var i = 0; i < 9; i++)
            CatalogItem(
              id: 'reward-$i',
              name: '$prefix reward $i',
              normalizedName: 'search-fixture-reward-$i',
            ),
        ],
        tasks: [
          for (var i = 0; i < 9; i++)
            quest(
              'q$i',
              name: '$prefix quest $i',
              finish: [CatalogItemReward(itemId: 'reward-$i', quantity: 1)],
            ),
        ],
      ),
    );
    final selection = h.services.selection;
    await tester.runAsync(
      () =>
          selection.selectManual(h.services.catalog.snapshot!.items['item-a']!),
    );
    selection.setFir(FirState.yes);
    await tester.pumpAndSettle();
    final oldHistory = h.services.history.rows.toList();
    await _nav(tester, 'quests');
    await _ctrlF(tester);
    expect(
      tester.widget<TextField>(_search).focusNode!.hasPrimaryFocus,
      isTrue,
    );
    await tester.enterText(_search, prefix);
    await tester.pumpAndSettle();
    final results = _key('quest-search-results');
    expect(
      find.descendant(of: results, matching: find.text('Quests')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: results,
        matching: find.text('Quests that reward an item'),
      ),
      findsOneWidget,
    );
    expect(find.text('More matches, keep typing'), findsNWidgets(2));
    expect(
      tester.getRect(results).bottom,
      lessThanOrEqualTo(_compact.height - 16),
    );
    for (var i = 1; i < 16; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    expect(find.text('$prefix reward 7').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(h.services.questTree.rewardItemId, 'reward-7');
    expect(node('q7').hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
    expect(selection.selectedId, 'item-a');
    expect(selection.fir, FirState.yes);
    expect(h.services.history.rows, orderedEquals(oldHistory));
  });

  testWidgets('Ctrl F belongs only to unobscured Quests', (tester) async {
    await _mount(tester, size: _compact);
    final hidden = find.byKey(
      const ValueKey('quest-search'),
      skipOffstage: false,
    );
    for (final area in ['map', 'scanner']) {
      await _nav(tester, area);
      await _ctrlF(tester);
      expect(tester.widget<TextField>(hidden).focusNode!.hasFocus, isFalse);
      expect(_key('quest-search-results'), findsNothing);
    }
    await _nav(tester, 'quests');
    await _ctrlF(tester);
    expect(
      tester.widget<TextField>(_search).focusNode!.hasPrimaryFocus,
      isTrue,
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    await _ctrlF(tester);
    expect(tester.widget<TextField>(hidden).focusNode!.hasFocus, isFalse);
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('compact inspector returns keyboard focus to the opening quest', (
    tester,
  ) async {
    final h = await _mount(tester, size: _compact);
    await _nav(tester, 'quests');
    await clickNode(tester, node('q'));
    expect(_inspector, findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(MenuItemButton, 'Show details'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_key('inspector-scrim'), findsOneWidget);
    expect(
      find.descendant(of: _inspector, matching: find.text('Debut')),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_key('inspector-scrim'), findsNothing);
    expect(
      tester
          .widget<Focus>(_key('quest-graph-focus'))
          .focusNode!
          .hasPrimaryFocus,
      isTrue,
    );
    expect(h.services.questTree.focusedId, 'q');
    expect(h.services.questTree.selectedId, 'q');
  });

  testWidgets(
    'closing quest details after switching to an empty trader focuses the toggle',
    (tester) async {
      final h = await _mount(tester, size: _compact);
      await _nav(tester, 'quests');
      await rightClick(tester, node('q'));
      await tester.tap(find.widgetWithText(MenuItemButton, 'Show details'));
      await tester.pumpAndSettle();
      expect(_key('inspector-scrim'), findsOneWidget);

      await installQuestCatalog(tester, h, questSnapshot(traders: traders));
      expect(find.text('No quest data for PvP yet'), findsOneWidget);
      expect(node('q'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(_key('inspector-scrim'), findsNothing);
      expect(
        tester
            .widget<IconButton>(_key('inspector-toggle'))
            .focusNode!
            .hasPrimaryFocus,
        isTrue,
      );
    },
  );

  testWidgets(
    'closing quest details ignores geometry from the previous trader',
    (tester) async {
      final h = await _mount(tester, size: _compact);
      await _nav(tester, 'quests');
      await rightClick(tester, node('q'));
      await tester.tap(find.widgetWithText(MenuItemButton, 'Show details'));
      await tester.pumpAndSettle();
      expect(_key('inspector-scrim'), findsOneWidget);

      h.services.questTree.switchTrader('mechanic');
      // Close before the graph can lay out the new trader.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(_key('inspector-scrim'), findsNothing);
      expect(node('gs1'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(_key('inspector-toggle'))
            .focusNode!
            .hasPrimaryFocus,
        isTrue,
      );
    },
  );

  testWidgets('no quest data opens the Item and map data section', (
    tester,
  ) async {
    final h = await pumpM1(tester);
    await installQuestCatalog(tester, h, questSnapshot());
    await _nav(tester, 'quests');
    await tester.tap(find.text('Open item data in Settings'));
    await tester.pumpAndSettle();
    final title = _key('settings-title-${SettingsSection.itemData.name}');
    expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
    expect(find.text('Back to Quests'), findsOneWidget);
  });
}
