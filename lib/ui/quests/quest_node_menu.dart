import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/local_progress_access.dart';
import '../../application/manual_progress_controller.dart';
import '../../application/quest_tree_controller.dart';
import '../../domain/local_progress.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import 'quest_edit_feedback.dart';
import 'quest_tree_layout.dart';
import 'quest_visuals.dart';

typedef _OpenQuestMenu = ({
  String id,
  QuestViewInput view,
  ProgressCatalog? catalog,
  QuestScrollRequest? request,
  ProgressWriteFence fence,
  ProgressTaskStatus? state,
  String? source,
  ShownChange? shown,
});

/// One window-clamped menu anchor for both pointer and keyboard graph picks.
class QuestNodeMenu extends StatefulWidget {
  /// Wraps the graph with its menu and returns focus through [graphFocus].
  const QuestNodeMenu({
    super.key,
    required this.controller,
    required this.graphFocus,
    required this.onShowDetails,
    required this.child,
  });

  /// The visible quest view and the only write path.
  final QuestTreeController controller;

  /// Focus target when the menu closes.
  final FocusNode graphFocus;

  /// Opens the inspector for a selected quest.
  final ValueChanged<String> onShowDetails;

  /// The graph occupying the anchor's coordinate space.
  final Widget child;

  @override
  State<QuestNodeMenu> createState() => QuestNodeMenuState();
}

/// Captures a menu's catalog identity, write scope and displayed Undo or Redo.
class QuestNodeMenuState extends State<QuestNodeMenu> {
  final _anchor = MenuController();
  final _first = FocusNode(debugLabel: 'First quest menu item');
  _OpenQuestMenu? _opened;

  QuestTreeController get _q => widget.controller;

  /// Whether the graph should yield keyboard input to the open menu.
  bool get isOpen => _opened != null;

  @override
  void initState() {
    super.initState();
    _q.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant QuestNodeMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != _q) {
      oldWidget.controller.removeListener(_changed);
      _q.addListener(_changed);
      _changed();
    }
  }

  @override
  void dispose() {
    _q.removeListener(_changed);
    _first.dispose();
    super.dispose();
  }

  /// Opens the menu at an offset in the graph viewport.
  void open(String id, Offset position) {
    final view = _q.view;
    if (view == null || !view.contains(id)) return;
    if (_anchor.isOpen) _anchor.close();
    final fence = _q.progress.writeFence();
    final next = (
      id: id,
      view: view,
      catalog: _q.catalogIdentity,
      request: _q.scrollRequest,
      fence: fence,
      state: _q.recordedState(id),
      source: _q.sourceLabel(id),
      shown: _q.shownChange(id, fence),
    );
    setState(() => _opened = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _valid(next)) {
        _anchor.open(position: position);
        _first.requestFocus();
      }
    });
  }

  bool _valid(_OpenQuestMenu opened) =>
      _opened == opened &&
      identical(_q.view, opened.view) &&
      _q.selectedId == opened.id &&
      identical(_q.scrollRequest, opened.request) &&
      identical(_q.catalogIdentity, opened.catalog) &&
      _q.writeScope == opened.fence.scope;

  void _changed() {
    final opened = _opened;
    if (opened == null) return;
    if (!_valid(opened)) {
      if (_anchor.isOpen) {
        _anchor.close();
      } else {
        _closed();
      }
    } else {
      setState(() {});
    }
  }

  void _closed() {
    if (_opened != null) setState(() => _opened = null);
  }

  VoidCallback _pick(_OpenQuestMenu opened, VoidCallback action) => () {
    if (!_valid(opened)) return;
    _anchor.close();
    widget.graphFocus.requestFocus();
    action();
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.ember;
    final opened = _opened;
    return MenuAnchor(
      controller: _anchor,
      childFocusNode: widget.graphFocus,
      useRootOverlay: true,
      onClose: _closed,
      style: MenuStyle(
        minimumSize: const WidgetStatePropertyAll(Size(220, 0)),
        elevation: const WidgetStatePropertyAll(10),
        backgroundColor: WidgetStatePropertyAll(colors.raised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStatePropertyAll(BorderSide(color: colors.hairlineStrong)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EmberRadius.l),
          ),
        ),
      ),
      menuChildren: opened == null || !_valid(opened)
          ? const []
          : _entries(context, opened),
      child: widget.child,
    );
  }

  List<Widget> _entries(BuildContext context, _OpenQuestMenu opened) {
    final q = _q;
    final colors = context.ember;
    final id = opened.id;
    final quest = q.task(id)!;
    final trader = opened.view.isExternal(id) ? q.owningTrader(quest) : null;
    final disabled = questEditDisabledReason(q, id);
    final failure = q.saveFailure(id);
    final stateShown = q.projectionCurrent ? opened.state : null;
    final known = questStateWord(stateShown);
    final source = q.projectionCurrent ? opened.source : null;
    final editStyle = MenuItemButton.styleFrom(
      minimumSize: const Size(0, 30),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      foregroundColor: colors.ink,
      textStyle: EmberType.control,
    );
    void mark(ProgressTaskStatus? state) => showQuestEditResult(
      context,
      q,
      q.setState(id, state, fence: opened.fence),
    );
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quest.name,
                style: EmberType.control,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                source == null ? known : '$known · $source',
                style: EmberType.label.copyWith(color: colors.inkTertiary),
              ),
            ],
          ),
        ),
      ),
      const Divider(height: 8),
      for (final (i, state) in questEditStates.indexed)
        MenuItemButton(
          focusNode: i == 0 && disabled == null ? _first : null,
          requestFocusOnHover: false,
          closeOnActivate: false,
          style: editStyle,
          leadingIcon: SizedBox(
            width: 16,
            child: stateShown == state
                ? Icon(Icons.check, size: 14, color: colors.accentText)
                : null,
          ),
          onPressed: disabled == null ? _pick(opened, () => mark(state)) : null,
          child: Semantics(
            inMutuallyExclusiveGroup: true,
            checked: stateShown == state,
            child: Text('Mark ${questStateWord(state).toLowerCase()}'),
          ),
        ),
      MenuItemButton(
        requestFocusOnHover: false,
        closeOnActivate: false,
        style: editStyle,
        onPressed: disabled == null && opened.state != null
            ? _pick(opened, () => mark(null))
            : null,
        trailingIcon: Text(
          'back to Unknown',
          style: EmberType.label.copyWith(color: colors.inkTertiary),
        ),
        child: const Text('Clear state'),
      ),
      if (opened.shown case final change?)
        MenuItemButton(
          requestFocusOnHover: false,
          closeOnActivate: false,
          style: editStyle,
          onPressed: disabled == null
              ? _pick(
                  opened,
                  () =>
                      showQuestEditResult(context, q, q.undoOrRedo(id, change)),
                )
              : null,
          child: Text(change.undo ? 'Undo last change' : 'Redo last change'),
        ),
      const Divider(height: 8),
      if (trader != null)
        MenuItemButton(
          focusNode: disabled != null ? _first : null,
          requestFocusOnHover: false,
          closeOnActivate: false,
          style: editStyle,
          onPressed: _pick(opened, () => q.openQuest(id)),
          child: Text("Open in ${trader.name}'s quests"),
        ),
      MenuItemButton(
        focusNode: disabled != null && trader == null ? _first : null,
        requestFocusOnHover: false,
        closeOnActivate: false,
        style: editStyle,
        onPressed: _pick(opened, () => widget.onShowDetails(id)),
        child: const Text('Show details'),
      ),
      Padding(
        key: const ValueKey('quest-menu-footnote'),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: SizedBox(
          width: 230,
          child: Text(
            failure ?? disabled ?? questEditHelp,
            style: EmberType.label.copyWith(
              color: failure == null ? colors.inkTertiary : colors.errInk,
            ),
          ),
        ),
      ),
    ];
  }
}
