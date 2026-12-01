import 'package:targrid_progress/targrid_progress.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/quest_tree_controller.dart';
import '../../domain/local_progress.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import '../labels.dart';
import 'quest_edit_feedback.dart';
import 'quest_visuals.dart';

/// The Quests area's selection or reward-filter details.
class QuestInspector extends StatelessWidget {
  /// Creates the panel over the screen's shared controller.
  const QuestInspector({
    super.key,
    required this.controller,
    required this.onOpenQuest,
  });

  /// Owns the selected quest, filter and progress projection.
  final QuestTreeController controller;

  /// Shows Tree and reveals the requested quest.
  final ValueChanged<String> onOpenQuest;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final selected = controller.selectedId;
      final task = selected == null ? null : controller.task(selected);
      final item = controller.rewardItemId;
      return SingleChildScrollView(
        key: const ValueKey('quest-inspector'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: switch ((task, item)) {
            (final CatalogTask task, _) => _details(context, task),
            (_, final String item) => _rewardDetails(item),
            _ => const [
              Text('No quest selected', style: EmberType.title),
              SizedBox(height: 6),
              _Note(
                'Select a quest to see what unlocks it and what it rewards. Right-click a quest to set its state.',
              ),
            ],
          },
        ),
      );
    },
  );

  List<Widget> _details(BuildContext context, CatalogTask task) {
    final q = controller;
    final trader = q.owningTrader(task);
    return [
      Text(task.name, style: EmberType.title),
      const SizedBox(height: 4),
      _Note(trader?.name ?? 'Other trader'),
      if (trader != null && q.view!.isExternal(task.id))
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () => onOpenQuest(task.id),
            child: Text("Open in ${trader.name}'s quests"),
          ),
        ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          _Flag('Kappa', task.kappaRequired),
          _Flag(
            'Lightkeeper',
            q.progress.progressCatalog?.hasLightkeeperRequirements == true
                ? task.lightkeeperRequired
                : null,
          ),
        ],
      ),
      _Section(
        'State',
        key: const ValueKey('quest-inspector-state'),
        children: [_StateControls(q, task.id)],
      ),
      _path(context, task),
      _unlocks(task),
      _Section(
        'Rewards',
        children: [
          _Phase(
            'On start',
            'Start rewards are not known',
            task.startItemRewards,
            q.itemName,
          ),
          const SizedBox(height: 8),
          _Phase(
            'On finish',
            'Finish rewards are not known',
            task.finishItemRewards,
            q.itemName,
          ),
        ],
      ),
    ];
  }

  Widget _path(BuildContext context, CatalogTask selected) {
    final q = controller;
    final path = q.unlockPath!;
    final ids = path.taskIds;
    final checked = path.uncheckedTaskIds;
    return _Section(
      'Unlock path',
      synopsis: ids.isEmpty
          ? null
          : '${ids.length} known quests before this one',
      children: [
        if (ids.isEmpty)
          _Note(
            checked.isEmpty
                ? 'Nothing; this quest has no prerequisite'
                : "This quest's prerequisites are not known.",
          ),
        for (final id in ids) _pathRow(q.task(id)!, selected),
        if (ids.isNotEmpty && checked.isNotEmpty)
          CustomPaint(
            painter: QuestBorder(
              color: context.ember.hairlineStrong,
              radius: EmberRadius.s,
              dashed: true,
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: _Note(
                'Prerequisites not known for: ${checked.map((id) => q.task(id)!.name).join(', ')}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _pathRow(CatalogTask task, CatalogTask selected) {
    final q = controller;
    final trader = q.owningTrader(task);
    final elsewhere = !q.view!.contains(task.id);
    final label = trader?.name ?? 'Other trader';
    final requirements = <(String, String?)>[
      for (final link in q.directUnlocks(task.id))
        if (q.onPath(link.dependentTaskId))
          (
            q.task(link.dependentTaskId)!.name,
            _statuses(link.requirement.statuses),
          ),
    ];
    final first = requirements.first.$2;
    final needed = requirements.every((entry) => entry.$2 == first)
        ? (first == null ? 'status not known' : 'needed $first')
        : requirements
              .map(
                (entry) => entry.$2 == null
                    ? '${entry.$1}: status not known'
                    : '${entry.$1} needs it ${entry.$2}',
              )
              .join('; ');
    return _QuestRow(
      key: ValueKey('quest-inspector-path-${task.id}'),
      name: task.name,
      contextLabel: elsewhere
          ? "in ${trader == null ? 'Other' : label}'s quests"
          : task.traderId != selected.traderId
          ? label
          : null,
      state: q.recordedState(task.id),
      detail: needed,
      onPressed: () => onOpenQuest(task.id),
    );
  }

  Widget _unlocks(CatalogTask selected) {
    final q = controller;
    final unlocks = q.directUnlocks(selected.id);
    return _Section(
      'Unlocks',
      children: [
        if (unlocks.isEmpty) const _Note('Nothing'),
        for (final edge in unlocks)
          _unlockRow(
            q.task(edge.dependentTaskId)!,
            selected,
            _statuses(edge.requirement.statuses),
          ),
      ],
    );
  }

  Widget _unlockRow(CatalogTask task, CatalogTask selected, String? statuses) =>
      _QuestRow(
        name: task.name,
        contextLabel: task.traderId != selected.traderId
            ? controller.owningTrader(task)?.name ?? 'Other trader'
            : null,
        state: controller.recordedState(task.id),
        detail: statuses == null ? 'status not known' : 'needs it $statuses',
        onPressed: () => onOpenQuest(task.id),
      );

  List<Widget> _rewardDetails(String item) {
    final q = controller;
    return [
      Text(q.itemName(item), style: EmberType.title),
      const SizedBox(height: 4),
      _Note(
        'Rewarded by ${q.rewardMatches.length} quests in ${modeLabel(q.mode)}',
      ),
      for (final trader in q.traders)
        if (q.rewardMatchesByTrader[trader.id] case final matches?)
          _Section(
            trader.name,
            synopsis: '${matches.length}',
            children: [
              for (final match in matches)
                _QuestRow(
                  key: ValueKey('quest-inspector-reward-${match.quest.id}'),
                  name: match.quest.name,
                  state: q.recordedState(match.quest.id),
                  detail: match.grants
                      .map(
                        (entry) =>
                            '${entry.phase == QuestRewardPhase.start ? 'On start' : 'On finish'} · ${_quantity(entry.quantity)}',
                      )
                      .join('; '),
                  onPressed: () => onOpenQuest(match.quest.id),
                ),
            ],
          ),
      const SizedBox(height: 10),
      const _Note(
        'Start rewards come when the quest is accepted, finish rewards when it is handed in. Stock unlocks are not counted.',
      ),
    ];
  }
}

String? _statuses(List<TaskStatus>? statuses) {
  if (statuses == null) return null;
  final known = <String>{};
  for (final status in statuses) {
    switch (status) {
      case TaskStatus.complete:
        known.add('finished');
      case TaskStatus.active:
        known.add('active');
      case TaskStatus.failed:
        known.add('failed');
      case TaskStatus.unknown:
        break;
    }
  }
  return known.isEmpty ? null : known.join(' or ');
}

String _quantity(int? quantity) =>
    quantity == null ? 'amount unknown' : '×$quantity';

class _StateControls extends StatelessWidget {
  const _StateControls(this.controller, this.id);

  final QuestTreeController controller;
  final String id;

  @override
  Widget build(BuildContext context) {
    final q = controller;
    final colors = context.ember;
    final state = q.recordedState(id);
    final source = q.sourceLabel(id);
    final fence = q.progress.writeFence();
    final shown = q.shownChange(id, fence);
    final disabled = questEditDisabledReason(q, id);
    final failure = q.saveFailure(id);
    final stone = TextStyle(color: colors.inkSecondary);
    final selected = state == null ? const <ProgressTaskStatus>{} : {state};
    final word = questStateWord(state);
    void mark(ProgressTaskStatus? value) =>
        showQuestEditResult(context, q, q.setState(id, value, fence: fence));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            QuestStateGlyph(state),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                source == null ? word : '$word · $source',
                style: EmberType.control,
              ),
            ),
            if (q.saving(id)) const _Note('Saving…'),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              label: 'Set state',
              child: SegmentedButton<ProgressTaskStatus>(
                segments: [
                  for (final value in questEditStates)
                    ButtonSegment(
                      value: value,
                      label: Text(questStateWord(value)),
                    ),
                ],
                emptySelectionAllowed: true,
                showSelectedIcon: false,
                selected: selected,
                style: ButtonStyle(
                  textStyle: const WidgetStatePropertyAll(EmberType.label),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (state) => state.contains(WidgetState.disabled)
                        ? colors.inkTertiary
                        : colors.inkSecondary,
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (state) => state.contains(WidgetState.selected)
                        ? colors.segmentOn
                        : Colors.transparent,
                  ),
                ),
                onSelectionChanged: disabled == null
                    ? (picked) {
                        if (picked.isNotEmpty) mark(picked.single);
                      }
                    : null,
              ),
            ),
            OutlinedButton(
              onPressed: disabled == null && state != null
                  ? () => mark(null)
                  : null,
              child: const Text('Clear'),
            ),
            if (shown != null)
              OutlinedButton(
                onPressed: disabled == null
                    ? () => showQuestEditResult(
                        context,
                        q,
                        q.undoOrRedo(id, shown),
                      )
                    : null,
                child: Text(
                  shown.undo ? 'Undo last change' : 'Redo last change',
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          failure == null ? disabled ?? questEditHelp : 'Not saved: $failure',
          style: EmberType.label.merge(
            failure == null ? stone : TextStyle(color: colors.errInk),
          ),
        ),
      ],
    );
  }
}

class _QuestRow extends StatelessWidget {
  const _QuestRow({
    super.key,
    required this.name,
    this.contextLabel,
    required this.state,
    required this.detail,
    required this.onPressed,
  });

  final String name;
  final String? contextLabel;
  final ProgressTaskStatus? state;
  final String detail;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(EmberRadius.s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: QuestStateGlyph(state),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: EmberType.control),
                  Wrap(
                    spacing: 6,
                    runSpacing: 1,
                    children: [
                      if (contextLabel case final label?) _Note(label),
                      _Note(questStateWord(state)),
                      _Note(detail),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Phase extends StatelessWidget {
  const _Phase(this.phase, this.unchecked, this.grants, this.itemName);

  final String phase;
  final String unchecked;
  final List<CatalogItemReward>? grants;
  final String Function(String) itemName;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Note(phase),
      const SizedBox(height: 3),
      if (grants case final rows?) ...[
        if (rows.isEmpty) const _Note('None'),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(itemName(row.itemId), style: EmberType.control),
                ),
                const SizedBox(width: 8),
                _Note(_quantity(row.quantity)),
              ],
            ),
          ),
      ] else
        _Note(unchecked),
    ],
  );
}

class _Flag extends StatelessWidget {
  const _Flag(this.name, this.required);

  final String name;
  final bool? required;

  @override
  Widget build(BuildContext context) {
    final color = context.ember;
    final description = switch (required) {
      true => 'required',
      false => 'not required',
      null => 'not checked',
    };
    return CustomPaint(
      painter: QuestBorder(
        color: color.hairlineStrong,
        radius: EmberRadius.s,
        dashed: required == null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: _Note('$name: $description'),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(
    this.heading, {
    super.key,
    this.synopsis,
    required this.children,
  });

  final String heading;
  final String? synopsis;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 11),
      const Divider(),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(heading, style: EmberType.uiHeading),
          if (synopsis case final text?) _Note(text),
        ],
      ),
      const SizedBox(height: 5),
      ...children,
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EmberType.label.copyWith(color: context.ember.inkSecondary),
  );
}
