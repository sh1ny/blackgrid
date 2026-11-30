import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/quest_tree_controller.dart';
import '../../domain/catalog.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import 'quest_visuals.dart';

/// Search for quest names and items with quest rewards.
class QuestSearch extends StatefulWidget {
  /// Creates a search field with the shell's Ctrl F target.
  const QuestSearch({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
  });

  /// Supplies results and accepts picks without touching item advice.
  final QuestTreeController controller;

  /// Focus target for Ctrl F.
  final FocusNode focusNode;

  /// Whether the effective catalog can supply results.
  final bool enabled;

  @override
  State<QuestSearch> createState() => _QuestSearchState();
}

class _QuestSearchState extends State<QuestSearch> {
  final _portal = OverlayPortalController();
  final _anchor = LayerLink();
  final _field = GlobalKey();
  final _query = TextEditingController();
  final _scroll = ScrollController();
  final _options = List.generate(16, (_) => GlobalKey(), growable: false);
  var _active = 0;
  QuestSearchResults? _found;
  GameMode? _mode;
  Object? _catalog;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_focusChanged);
    widget.controller.addListener(_catalogChanged);
  }

  @override
  void didUpdateWidget(covariant QuestSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_focusChanged);
      widget.focusNode.addListener(_focusChanged);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_catalogChanged);
      widget.controller.addListener(_catalogChanged);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_focusChanged);
    widget.controller.removeListener(_catalogChanged);
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!widget.focusNode.hasFocus && _portal.isShowing) _portal.hide();
  }

  void _catalogChanged() {
    final q = widget.controller;
    if (_portal.isShowing &&
        (_mode != q.mode || !identical(_catalog, q.catalogIdentity))) {
      _portal.hide();
    }
  }

  void _change(String value) {
    _mode = widget.controller.mode;
    _catalog = widget.controller.catalogIdentity;
    _active = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (value.trim().isEmpty) {
      if (_portal.isShowing) _portal.hide();
      return;
    }
    setState(() => _found = widget.controller.search(value));
    if (!_portal.isShowing) _portal.show();
  }

  void _clear() {
    _portal.hide();
    _query.clear();
  }

  void _pick(int index) {
    final found = _found;
    if (found == null) return;
    _clear();
    if (index < found.quests.length) {
      widget.controller.chooseQuest(found.quests[index].id);
    } else {
      widget.controller.chooseReward(
        found.items[index - found.quests.length].id,
      );
    }
    widget.focusNode.unfocus();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if ((event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        !_portal.isShowing) {
      return KeyEventResult.ignored;
    }
    final found = _found!;
    final count = found.quests.length + found.items.length;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        _clear();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowUp:
        if (count == 0) return KeyEventResult.handled;
        final delta = event.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1;
        setState(() => _active = (_active + delta).clamp(0, count - 1));
        if (_options[_active].currentContext case final target?) {
          Scrollable.ensureVisible(
            target,
            alignmentPolicy: delta == 1
                ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
                : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          );
        }
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        if (count != 0) _pick(_active);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) {
        final field = _field.currentContext?.findRenderObject() as RenderBox?;
        final bottom =
            field?.localToGlobal(Offset(0, field.size.height)).dy ?? 0;
        final height = math.max(
          0.0,
          MediaQuery.sizeOf(context).height - bottom - 16,
        );
        final found = _found!;
        final colors = context.ember;
        return Align(
          alignment: Alignment.topLeft,
          child: CompositedTransformFollower(
            link: _anchor,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            child: TextFieldTapRegion(
              child: SizedBox(
                key: const ValueKey('quest-search-results'),
                width: constraints.maxWidth,
                child: Material(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(EmberRadius.l),
                    side: BorderSide(color: colors.hairlineStrong),
                  ),
                  color: colors.raised,
                  elevation: 8,
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: height),
                    child: SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.all(6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (found.quests.isEmpty && found.items.isEmpty)
                            const _SearchLabel(
                              'No quest or reward item matches',
                            ),
                          if (found.quests.isNotEmpty) ...[
                            const _SearchLabel('Quests'),
                            for (final (i, quest) in found.quests.indexed)
                              _result(
                                context,
                                i,
                                quest.name,
                                Icons.account_tree_outlined,
                              ),
                            if (found.moreQuests)
                              const _SearchLabel('More matches, keep typing'),
                          ],
                          if (found.items.isNotEmpty) ...[
                            if (found.quests.isNotEmpty)
                              const Divider(height: 9),
                            const _SearchLabel('Quests that reward an item'),
                            for (final (i, item) in found.items.indexed)
                              _result(
                                context,
                                i + found.quests.length,
                                item.name,
                                questRewardIcon,
                              ),
                            if (found.moreItems)
                              const _SearchLabel('More matches, keep typing'),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: CompositedTransformTarget(
        link: _anchor,
        key: _field,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _key,
          child: TextField(
            key: const ValueKey('quest-search'),
            controller: _query,
            focusNode: widget.focusNode,
            enabled: widget.enabled,
            onChanged: _change,
            style: EmberType.body,
            decoration: const InputDecoration(
              hintText: 'Find quest or reward item',
              prefixIconConstraints: BoxConstraints.tightFor(width: 30),
              prefixIcon: Icon(Icons.search, size: 15),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _result(
    BuildContext context,
    int index,
    String label,
    IconData icon,
  ) => InkWell(
    key: _options[index],
    canRequestFocus: false,
    borderRadius: BorderRadius.circular(EmberRadius.m),
    onTap: () => _pick(index),
    child: Semantics(
      selected: index == _active,
      child: Ink(
        color: index == _active ? context.ember.hover : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              Icon(icon, size: 14, color: context.ember.inkSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: EmberType.control,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SearchLabel extends StatelessWidget {
  const _SearchLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 3),
    child: Text(
      text,
      style: EmberType.label.copyWith(color: context.ember.inkTertiary),
    ),
  );
}
