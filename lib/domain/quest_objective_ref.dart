/// Identifies a quest objective within its task.
final class QuestObjectiveRef {
  /// Creates a reference to objective [objectiveId] of task [taskId].
  const QuestObjectiveRef(this.taskId, this.objectiveId);

  /// The task ID.
  final String taskId;

  /// The objective ID.
  final String objectiveId;
}
