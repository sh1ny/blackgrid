import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart'
    show PointerScrollEvent, kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:targrid/application/app_services.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/domain/map_coordinates.dart' show ViewportPoint;
import 'package:targrid/maps/runtime_artwork_plan.dart';
import 'package:targrid/maps/runtime_artwork_store.dart';
import 'package:targrid/ui/app.dart';
import 'package:targrid/ui/marker_popup.dart';
import 'package:targrid/ui/settings/settings_page.dart';
import 'package:targrid/ui/settings/settings_section.dart';

import '../maps/support/runtime_artwork_fixture.dart';
import '../support/pump_async.dart';

void main() {
  late ({RuntimeArtworkPlan plan, Map<Uri, Uint8List> originals}) fixture;
  late Directory profile;
  late _ObservedStore store;
  late List<Uri> artworkGets;
  final dialog = find.byType(AlertDialog);
  Finder downloadInDialog() =>
      find.descendant(of: dialog, matching: find.text('Download maps'));
  Finder row(String id, String text) => find.descendant(
    of: find.byKey(ValueKey('map-artwork-$id'), skipOffstage: false),
    matching: find.text(text, skipOffstage: false),
  );

  setUpAll(() async => fixture = await syntheticArtwork());
  setUp(() async {
    profile = await Directory.systemTemp.createTemp('targrid-maps-ui-');
    store = _ObservedStore(profile);
    artworkGets = [];
  });
  tearDown(() => profile.delete(recursive: true));

  Future<AppServices> show(
    WidgetTester tester, {
    Future<http.Response> Function(Uri, Uint8List)? artworkResponse,
  }) async {
    tester.view.physicalSize = const Size(1672, 941);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final services = (await tester.runAsync(() async {
      final services = AppServices(
        artworkStore: store,
        loadArtworkPlan: () async => fixture.plan,
        database: BlackgridDatabase(NativeDatabase.memory()),
        client: MockClient((req) async {
          final data = fixture.originals[req.url];
          if (data == null) return http.Response('', 404);
          artworkGets.add(req.url);
          return await artworkResponse?.call(req.url, data) ??
              http.Response.bytes(data, 200);
        }),
      );
      await services.initialize();
      return services;
    }))!;
    addPumpedTearDown(tester, services.dispose);
    await tester.pumpWidget(BlackgridApp(services: services));
    await pumpUntilComplete(tester, () => store.promptRead.future);
    await tester.pumpAndSettle();
    return services;
  }

  testWidgets(
    'first-run consent names the hosts, opens Maps, and shows ordered per-map progress',
    (tester) async {
      final customsEntered = Completer<void>();
      final releaseCustoms = Completer<void>();
      final services = await show(
        tester,
        artworkResponse: (url, bytes) async {
          if (url.host == 'assets.tarkov.dev') {
            if (!customsEntered.isCompleted) customsEntered.complete();
            await releaseCustoms.future;
          }
          return http.Response.bytes(bytes, 200);
        },
      );
      expect(dialog, findsOneWidget);
      expect(find.textContaining('tarkov.dev'), findsOneWidget);
      expect(find.textContaining('GitHub'), findsOneWidget);
      expect(artworkGets, isEmpty);
      await pumpUntilComplete(
        tester,
        () => services.settings.setMap('factory'),
      );
      await tester.tap(downloadInDialog());
      try {
        await pumpUntilComplete(tester, () => customsEntered.future);
        await tester.pumpAndSettle();
        final page = tester.widget<SettingsPage>(find.byType(SettingsPage));
        expect(page.section, SettingsSection.maps);
        expect(row('factory', 'Ready'), findsOneWidget);
        expect(row('customs', 'Downloading…'), findsOneWidget);
        final busy = find.widgetWithText(FilledButton, 'Downloading maps…');
        expect(tester.widget<FilledButton>(busy).onPressed, isNull);
        await tester.tap(find.text('Back to Map'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsPage), findsNothing);
        expect(services.artwork!.installing, isTrue);
        final viewport = find.byKey(const Key('native-map-viewport'));
        final before = services.maps.transform;
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: tester.getCenter(viewport),
            scrollDelta: const Offset(0, -40),
          ),
        );
        await tester.pumpAndSettle();
        expect(services.maps.transform, isNot(before));
      } finally {
        releaseCustoms.complete();
      }
      await pumpUntilComplete(tester, services.artwork!.install);
      expect(
        artworkGets,
        unorderedEquals(
          fixture.plan.sourcesByHash.values.map((source) => source.uri),
        ),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets('unavailable viewport exposes no canvas markers or pins', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final services = await show(tester);
      await tester.tap(find.text('Not now'));
      await pumpUntilComplete(tester, () => store.promptWritten.future);
      await pumpUntilComplete(
        tester,
        () => services.settings.setMap('customs'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Map unavailable'), findsOneWidget);

      final viewport = find.byKey(const Key('native-map-viewport'));
      final rect = tester.getRect(viewport);
      final retry = tester
          .getRect(find.text('Open Maps in Settings'))
          .inflate(16);
      Offset anchor(ViewportPoint point) =>
          rect.topLeft + Offset(point.x, point.y);
      final marker = services.maps.visibleMarkers().firstWhere((item) {
        final position = anchor(item.viewportPoint);
        return rect.deflate(100).contains(position) &&
            !retry.contains(position);
      });
      final point = anchor(marker.viewportPoint);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(find.byType(MarkerPopup), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp('^${RegExp.escape(marker.marker.name)}, '),
        ),
        findsNothing,
      );

      await tester.tapAt(point, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: dialog, matching: find.text('Add pin')),
        findsNothing,
      );
      final before = services.maps.transform;
      await tester.sendEventToBinding(
        PointerScrollEvent(position: point, scrollDelta: const Offset(0, -40)),
      );
      await tester.pumpAndSettle();
      expect(services.maps.transform, before);
      expect(artworkGets, isEmpty);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'Not now survives reopening and Settings offers an explicit retry after a refused Labyrinth map',
    (tester) async {
      final first = await show(tester);
      expect(dialog, findsOneWidget);
      await tester.tap(find.text('Not now'));
      await pumpUntilComplete(tester, () => store.promptWritten.future);
      await tester.pumpAndSettle();
      expect(find.text('Map unavailable'), findsOneWidget);
      await tester.tap(find.text('Open Maps in Settings'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SettingsPage>(find.byType(SettingsPage)).section,
        SettingsSection.maps,
      );
      expect(artworkGets, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpUntilComplete(tester, first.dispose);
      store = _ObservedStore(profile);
      var refuseLabyrinth = true;
      final requestedLabyrinth = Completer<void>();
      final retryLabyrinth = Completer<void>();
      final services = await show(
        tester,
        artworkResponse: (url, bytes) async {
          if (url.path.endsWith('/labyrinth.svg')) {
            if (refuseLabyrinth) {
              requestedLabyrinth.complete();
              return http.Response('damaged', 200);
            }
            retryLabyrinth.complete();
          }
          return http.Response.bytes(bytes, 200);
        },
      );
      expect(dialog, findsNothing);
      expect(artworkGets, isEmpty);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      final sidebar = find.byKey(const Key('settings-sidebar'));
      await tester.tap(
        find.descendant(of: sidebar, matching: find.text('Maps')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('tarkov.dev'), findsOneWidget);
      expect(find.textContaining('GitHub'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Download maps'));
      await pumpUntilComplete(tester, () => requestedLabyrinth.future);
      await pumpUntilComplete(tester, services.artwork!.install);
      expect(row('labyrinth', 'Map unavailable'), findsOneWidget);
      expect(row('labyrinth', 'Labyrinth'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(
            const ValueKey('map-artwork-labyrinth'),
            skipOffstage: false,
          ),
          matching: find.textContaining(
            'artwork hash did not match',
            skipOffstage: false,
          ),
        ),
        findsOneWidget,
      );
      refuseLabyrinth = false;
      await tester.tap(find.widgetWithText(FilledButton, 'Retry download'));
      await pumpUntilComplete(tester, () => retryLabyrinth.future);
      await pumpUntilComplete(tester, services.artwork!.install);
      expect(row('labyrinth', 'Ready'), findsOneWidget);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'a failed Not now save reports the failure and admits no requests',
    (tester) async {
      await show(tester);
      await tester.runAsync(
        () =>
            Directory('${profile.path}/map-art/prompt-seen')
                .create(recursive: true),
      );
      await tester.tap(find.text('Not now'));
      await pumpUntilComplete(tester, () => store.promptWritten.future);
      await tester.pump();
      expect(
        find.text('Could not save your map download choice.'),
        findsOneWidget,
      );
      expect(artworkGets, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

class _ObservedStore extends RuntimeArtworkStore {
  _ObservedStore(super.profile);
  final promptRead = Completer<void>();
  final promptWritten = Completer<void>();

  @override
  Future<bool> promptSeen() async {
    try {
      return await super.promptSeen();
    } finally {
      if (!promptRead.isCompleted) promptRead.complete();
    }
  }

  @override
  Future<void> rememberPrompt() async {
    try {
      await super.rememberPrompt();
    } finally {
      promptWritten.complete();
    }
  }
}
