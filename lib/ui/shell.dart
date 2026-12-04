import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../application/app_services.dart';
import '../application/scan_coordinator.dart';
import '../domain/catalog.dart';
import 'brand_lockup.dart';
import 'answer_strip.dart';
import 'import_dialog.dart';
import 'labels.dart';
import 'map_inspector.dart';
import 'map_screen.dart';
import 'quests/quest_inspector.dart';
import 'quests/quests_screen.dart';
import 'raid_timer_strip.dart';
import 'scanner_inspector.dart';
import 'scanner_screen.dart';
import 'settings/commit_field.dart';
import 'settings/map_artwork_settings.dart';
import 'settings/settings_page.dart';
import 'settings/settings_section.dart';
import 'stats_dialog.dart';
import 'top_item_search.dart';
import 'ember/theme_access.dart';
import 'ember/ember_tokens.dart';

class BlackgridShell extends StatefulWidget {
  const BlackgridShell({super.key, required this.services});
  final AppServices services;
  @override
  State<BlackgridShell> createState() => _BlackgridShellState();
}

/// What the shell remembers while the Settings page is open.
///
/// The page is a view state of the shell, not a route: the areas and the
/// inspector stay mounted underneath, so closing it shows them as they were.
class _SettingsView {
  const _SettingsView({required this.backArea, this.section, this.request = 0});

  /// The area the page was opened from, which Back returns to.
  final int backArea;

  /// The section the latest link asked for, or `null` for none.
  final SettingsSection? section;

  /// The number of the latest request, which rises with every link.
  final int request;

  /// The same view retargeted at [section] under a higher request number.
  _SettingsView retarget(SettingsSection section) =>
      _SettingsView(backArea: backArea, section: section, request: request + 1);
}

class _BlackgridShellState extends State<BlackgridShell> {
  static const _questsArea = 2;
  final _questScreen = GlobalKey<QuestsScreenState>();
  String? _questInspectorOpener;

  int selected = 0;
  bool inspectorOpen = false;
  bool inspectorVisible = false;
  bool inspectorEverOpened = false;
  bool _wasOverlay = false;
  bool _inspectorInitialized = false;
  final inspectorScope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  final query = TextEditingController();
  final searchFocus = FocusNode();
  final inspectorFocus = FocusNode();

  /// The shell's own focus node, which takes focus back when Settings closes.
  final _rootFocus = FocusNode();

  /// Commits the page's pending text edits before it closes.
  final _settingsFlush = SettingsFlushController();

  /// The open Settings page, or `null` while it is closed.
  _SettingsView? _settings;

  @override
  void initState() {
    super.initState();
    query.text = widget.services.selection.query;
    if (widget.services.artwork != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_offerMapArtwork());
      });
    }
  }

  Future<void> _offerMapArtwork() async {
    final artwork = widget.services.artwork!;
    if (!await artwork.shouldOfferDownload() || !mounted) return;
    final download = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Download map artwork?'),
        content: const Text(mapArtworkHosts),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Download maps'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final remembered = await artwork.rememberPrompt();
    if (!mounted) return;
    final message = artwork.message;
    if (!remembered && message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    if (download == true) {
      _openSettings(section: SettingsSection.maps);
      unawaited(artwork.install());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_inspectorInitialized) {
      _inspectorInitialized = true;
      inspectorOpen = MediaQuery.sizeOf(context).width > 1080;
      inspectorVisible = inspectorOpen;
      inspectorEverOpened = inspectorOpen;
      _wasOverlay = !inspectorOpen;
    }
  }

  @override
  void dispose() {
    query.dispose();
    searchFocus.dispose();
    inspectorFocus.dispose();
    _rootFocus.dispose();
    inspectorScope.dispose();
    super.dispose();
  }

  void _showQuestDetails(String questId) {
    _questInspectorOpener = questId;
    _setInspectorOpen(true);
  }

  void _setInspectorOpen(bool open) {
    setState(() {
      inspectorOpen = open;
      if (open) {
        inspectorVisible = true;
        inspectorEverOpened = true;
      }
    });
    if (open && MediaQuery.sizeOf(context).width <= 1080) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && inspectorOpen) inspectorScope.requestFocus();
      });
    } else if (!open) {
      final opener = _questInspectorOpener;
      _questInspectorOpener = null;
      if (selected != _questsArea ||
          opener == null ||
          _questScreen.currentState?.restoreQuestFocus(opener) != true) {
        inspectorFocus.requestFocus();
      }
    }
  }

  /// Opens the Settings page in place of the answer strip and the main column.
  ///
  /// With a [section], the page scrolls to it and focuses its title. While the
  /// page is already open, a section only retargets it and Back keeps the
  /// area the page was first opened from; no section changes nothing.
  void _openSettings({SettingsSection? section}) {
    final open = _settings;
    if (open != null) {
      if (section != null) setState(() => _settings = open.retarget(section));
      return;
    }
    setState(() {
      _settings = _SettingsView(
        backArea: selected,
        section: section,
        request: section == null ? 0 : 1,
      );
    });
  }

  /// Closes the Settings page, the one path every close goes through.
  ///
  /// Pending text edits start their commit first. The page unmounts in the
  /// same frame, which a field survives because it ignores a result that
  /// arrives after it is gone. [area] shows that area instead of the one the
  /// page was opened from.
  void _closeSettings({int? area}) {
    final open = _settings;
    if (open == null) return;
    unawaited(_settingsFlush.flush());
    setState(() {
      selected = area ?? open.backArea;
      _settings = null;
    });
    // Focus moves once the page is gone, so leaving its field is not a second
    // commit of the same text.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _settings == null) _rootFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return _shell(context, settings);
  }

  Widget _shell(BuildContext context, _SettingsView? settings) => Shortcuts(
    shortcuts: {
      const SingleActivator(LogicalKeyboardKey.keyK, control: true):
          const _SearchIntent(),
      if (selected == _questsArea && settings == null)
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            const _QuestSearchIntent(),
      const SingleActivator(LogicalKeyboardKey.escape):
          const _CloseInspectorIntent(),
    },
    child: Actions(
      actions: {
        _CloseInspectorIntent: CallbackAction<_CloseInspectorIntent>(
          onInvoke: (_) {
            if (_settings != null) {
              _closeSettings();
            } else if (inspectorOpen && inspectorScope.hasFocus) {
              _setInspectorOpen(false);
            }
            return null;
          },
        ),
        _SearchIntent: CallbackAction<_SearchIntent>(
          onInvoke: (_) {
            searchFocus.requestFocus();
            return null;
          },
        ),
        _QuestSearchIntent: CallbackAction<_QuestSearchIntent>(
          onInvoke: (_) {
            _questScreen.currentState?.focusSearch();
            return null;
          },
        ),
      },
      child: Focus(
        focusNode: _rootFocus,
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact =
                        constraints.maxWidth < 1300 ||
                        MediaQuery.textScalerOf(context).scale(1) > 1.2;
                    return Container(
                      key: const Key('shell-top-bar'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: context.ember.canvas,
                        border: Border(
                          bottom: BorderSide(color: context.ember.hairline),
                        ),
                      ),
                      child: compact
                          ? Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: _headerItems(compact: true),
                            )
                          : Row(children: _headerItems(compact: false)),
                    );
                  },
                ),
                Offstage(
                  offstage: settings != null,
                  child: ExcludeFocus(
                    excluding: settings != null,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * .55,
                      ),
                      child: SingleChildScrollView(
                        child: AnswerStrip(services: widget.services),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Offstage(
                          offstage: settings != null,
                          child: ExcludeFocus(
                            excluding: settings != null,
                            child: _main(),
                          ),
                        ),
                      ),
                      if (settings != null)
                        Positioned.fill(
                          child: SettingsPage(
                            services: widget.services,
                            alerts: widget.services.alerts,
                            screenshotCleanup:
                                widget.services.screenshotCleanup,
                            backLabel:
                                'Back to ${_areaName(settings.backArea)}',
                            onBack: _closeSettings,
                            flush: _settingsFlush,
                            section: settings.section,
                            request: settings.request,
                          ),
                        ),
                    ],
                  ),
                ),
                ListenableBuilder(
                  listenable: widget.services.scanner,
                  builder: (context, _) => widget.services.scanner.error == null
                      ? const SizedBox.shrink()
                      : Text(
                          widget.services.scanner.error!,
                          key: const Key('status-live-scan-error'),
                        ),
                ),
                Container(
                  key: const Key('shell-status-bar'),
                  width: double.infinity,
                  height: 28 * MediaQuery.textScalerOf(context).scale(1),
                  decoration: BoxDecoration(
                    color: context.ember.canvas,
                    border: Border(
                      top: BorderSide(color: context.ember.hairline),
                    ),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          widget.services.catalog,
                          widget.services.progress,
                          widget.services.scanner,
                          widget.services.mapSession,
                        ]),
                        builder: (context, _) => Row(
                          children: [
                            PopupMenuButton<GameMode>(
                              key: const Key('status-game-mode'),
                              tooltip:
                                  widget
                                          .services
                                          .mapSession
                                          .state
                                          .detectedMode ==
                                      GameMode.unknown
                                  ? 'Choose game mode'
                                  : 'The game log currently determines the active mode',
                              onSelected: widget.services.setMode,
                              itemBuilder: (context) => [
                                for (final mode in GameMode.values)
                                  PopupMenuItem(
                                    value: mode,
                                    child: Text(modeLabel(mode)),
                                  ),
                              ],
                              child: Text(
                                'Game mode ${modeLabel(widget.services.catalog.mode)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 22),
                            InkWell(
                              key: const Key('status-item-data'),
                              onTap: () => _openSettings(
                                section: SettingsSection.itemData,
                              ),
                              child: Text(
                                'Item data ${catalogStatusLabel(widget.services.catalog.status)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 22),
                            InkWell(
                              key: const Key('status-progress'),
                              onTap: () => _openSettings(
                                section: SettingsSection.localProgress,
                              ),
                              child: Text(
                                'Progress ${progressStatusLabel(widget.services.progress.status)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 22),
                            ListenableBuilder(
                              listenable: widget.services.scanner,
                              builder: (context, _) => InkWell(
                                key: const Key('status-live-scan'),
                                onTap: () =>
                                    widget.services.scanner.setLiveScan(
                                      !widget.services.scanner.switchOn,
                                    ),
                                child: _liveScanFooter(
                                  widget.services.scanner.status.state,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// The three mounted areas and the inspector, hidden behind Settings.
  Widget _main() => LayoutBuilder(
    builder: (context, constraints) {
      final overlay = MediaQuery.sizeOf(context).width <= 1080;
      if (overlay != _wasOverlay) {
        _wasOverlay = overlay;
        if (overlay && inspectorOpen) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && inspectorOpen && _wasOverlay) {
              inspectorScope.requestFocus();
            }
          });
        }
      }
      final panelWidth = 352.0.clamp(0.0, constraints.maxWidth);
      return Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                14,
                inspectorOpen && !overlay ? panelWidth + 28 : 14,
                14,
              ),
              child: IndexedStack(
                index: selected,
                children: [
                  MapScreen(
                    key: const PageStorageKey('map'),
                    services: widget.services,
                    onOpenMapsSettings: () =>
                        _openSettings(section: SettingsSection.maps),
                  ),
                  ScannerScreen(
                    key: const PageStorageKey('scanner'),
                    services: widget.services,
                  ),
                  ExcludeFocus(
                    excluding: selected != _questsArea,
                    child: QuestsScreen(
                      key: _questScreen,
                      controller: widget.services.questTree,
                      onOpenItemData: () =>
                          _openSettings(section: SettingsSection.itemData),
                      onShowDetails: _showQuestDetails,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (inspectorOpen && overlay)
            Positioned.fill(
              child: GestureDetector(
                key: const Key('inspector-scrim'),
                onTap: () => _setInspectorOpen(false),
                child: ColoredBox(color: context.ember.scrim),
              ),
            ),
          if (inspectorEverOpened)
            AnimatedPositioned(
              top: 14,
              bottom: 14,
              right: inspectorOpen ? 14 : -panelWidth,
              width: panelWidth,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : EmberMotion.panel,
              curve: EmberMotion.panelEase,
              onEnd: () {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !inspectorOpen && inspectorVisible) {
                    setState(() => inspectorVisible = false);
                  }
                });
              },
              child: Offstage(
                offstage: !inspectorVisible,
                child: FocusScope(
                  node: inspectorScope,
                  canRequestFocus: inspectorOpen,
                  descendantsAreFocusable: inspectorOpen,
                  descendantsAreTraversable: inspectorOpen,
                  child: SizedBox(
                    key: const Key('shell-inspector'),
                    child: inspectorOpen
                        ? switch (selected) {
                            1 => ScannerInspector(services: widget.services),
                            _questsArea => Material(
                              color: context.ember.panel,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  EmberRadius.l,
                                ),
                                side: BorderSide(color: context.ember.hairline),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: QuestInspector(
                                controller: widget.services.questTree,
                                onOpenQuest: (id) =>
                                    _questScreen.currentState?.openQuest(id),
                              ),
                            ),
                            _ => ListView(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(EmberSpace.md),
                                  child: MapInspector(
                                    services: widget.services,
                                  ),
                                ),
                              ],
                            ),
                          }
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  String _areaName(int area) => switch (area) {
    1 => 'Scanner',
    _questsArea => 'Quests',
    _ => 'Map',
  };

  List<Widget> _headerItems({required bool compact}) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final search = SizedBox(
      width: compact ? 150 : null,
      height: 39 * scale,
      child: TopItemSearch(
        services: widget.services,
        controller: query,
        focusNode: searchFocus,
        onPicked: _closeSettings,
      ),
    );
    final items = <Widget>[
      BrandLockup.topBar(compact: compact),
      _areaSwitch(),
      if (compact)
        search
      else
        // One slot takes all the free width, with the capped search at its
        // start, so the tools after it always end at the bar's right edge.
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: search,
            ),
          ),
        ),
      RaidTimerStrip(controller: widget.services.raidTimers),
      IconButton(
        key: const Key('inspector-toggle'),
        focusNode: inspectorFocus,
        style: IconButton.styleFrom(
          minimumSize: const Size(36, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        tooltip: inspectorOpen ? 'Close inspector' : 'Open inspector',
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        padding: EdgeInsets.zero,
        // The inspector is hidden while Settings is open.
        onPressed: _settings != null
            ? null
            : () => _setInspectorOpen(!inspectorOpen),
        icon: const Icon(Icons.vertical_split_outlined),
      ),
      _headerAction(
        'Stats',
        Icons.bar_chart,
        compact,
        () => showStats(context, widget.services.localStats),
      ),
      _headerAction(
        'Import',
        Icons.file_open_outlined,
        compact,
        () => showLegacyImport(context, widget.services),
      ),
      _headerAction(
        'Settings',
        Icons.settings_outlined,
        compact,
        _openSettings,
      ),
    ];
    if (compact) return items;
    return [
      for (final (index, item) in items.indexed) ...[
        if (index > 0) const SizedBox(width: 8),
        item,
      ],
    ];
  }

  Widget _liveScanFooter(LiveScanState state) {
    final scanner = widget.services.scanner;
    final text = switch (state) {
      LiveScanState.off => 'Live scan off · no capture',
      LiveScanState.starting => 'Live scan starting',
      LiveScanState.ready => switch (scanner.hotkeyState) {
        ScanHotkeyRegistered(:final key) =>
          'Live scan on · ${key.label} or click',
        ScanHotkeyUnavailable(:final reason) =>
          'Live scan on · click ($reason)',
        _ => 'Live scan on · click',
      },
      LiveScanState.stopping => 'Live scan stopping',
      LiveScanState.unavailable =>
        'Live scan unavailable · ${scanner.status.reason ?? "reason unknown"}',
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const Key('live-scan-state-dot'),
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: state == LiveScanState.ready
                ? context.ember.accentText
                : context.ember.inkTertiary,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(color: context.ember.inkSecondary, fontSize: 11),
        ),
      ],
    );
  }

  Widget _headerAction(
    String label,
    IconData icon,
    bool compact,
    VoidCallback onPressed,
  ) => compact
      ? IconButton(tooltip: label, onPressed: onPressed, icon: Icon(icon))
      : Tooltip(
          message: label,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
          ),
        );

  /// The Map, Scanner and Quests switch.
  ///
  /// While Settings is open the selection is empty, so choosing any area,
  /// including the one Settings was opened from, closes Settings to it.
  Widget _areaSwitch() => SegmentedButton<int>(
    showSelectedIcon: false,
    emptySelectionAllowed: true,
    style: SegmentedButton.styleFrom(
      minimumSize: const Size(0, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    ),
    segments: [
      ButtonSegment(
        value: 0,
        icon: const Icon(Icons.map_outlined, size: 20),
        label: const Text('Map', key: Key('nav-map')),
      ),
      ButtonSegment(
        value: 1,
        icon: const Icon(Icons.center_focus_weak, size: 20),
        label: const Text('Scanner', key: Key('nav-scanner')),
      ),
      const ButtonSegment(
        value: _questsArea,
        icon: Icon(Icons.account_tree_outlined, size: 20),
        label: Text('Quests', key: Key('nav-quests')),
      ),
    ],
    selected: _settings != null ? const <int>{} : {selected},
    onSelectionChanged: (choice) {
      // Pressing the shown area again would empty the selection.
      if (choice.isEmpty) return;
      final index = choice.single;
      if (_settings != null) {
        _closeSettings(area: index);
      } else {
        setState(() => selected = index);
      }
    },
  );
}

class _SearchIntent extends Intent {
  const _SearchIntent();
}

class _QuestSearchIntent extends Intent {
  const _QuestSearchIntent();
}

class _CloseInspectorIntent extends Intent {
  const _CloseInspectorIntent();
}
