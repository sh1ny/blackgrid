import 'catalog.dart';
import 'local_progress.dart';
import 'raid_lifecycle.dart';

/// The shared notification identity within one session folder.
typedef TaskLogMessageKey = (String folder, String messageId);

/// The first accepted physical record and its immutable ledger event.
typedef TaskLogReceipt = ({LogRecordId record, ProgressEvent event});

/// A task event and its source metadata for a transactional log append.
typedef TaskLogWrite = ({
  LogRecordId record,
  ProgressEvent event,
  String? messageId,
});

/// Gives a physical task record its deterministic cycle-specific event ID.
///
/// The stored file tags are fixed, not derived from Dart enum names.
String? taskLogEventId(LogRecordId record, String cycleId) {
  final file = switch (record.file) {
    LogFile.backend => 'backend',
    LogFile.pushNotifications => 'pushNotifications',
    LogFile.application => null,
  };
  return file == null
      ? null
      : 'log1|$cycleId|${record.folder}|$file|${record.offset}';
}

/// Maps a task observation to a durable log event, or `null` if its mode or identity is invalid.
ProgressEvent? taskLogEvent({
  required TaskTransition transition,
  required String cycleId,
  required String deviceId,
}) {
  final mode = transition.mode;
  if (mode == null || mode == GameMode.unknown) return null;

  final eventId = taskLogEventId(transition.id, cycleId);
  if (eventId == null) return null;
  try {
    ProgressEventCodec.validateIdentity(eventId);
    ProgressEventCodec.validateIdentity(cycleId);
    ProgressEventCodec.validateIdentity(deviceId);
    ProgressEventCodec.validateIdentity(transition.taskId);
  } on FormatException {
    return null;
  }
  return ProgressEvent(
    eventId: eventId,
    deviceId: deviceId,
    occurredAtMs: transition.time.millisecondsSinceEpoch,
    scope: ProgressScope(mode: mode, cycleId: cycleId),
    source: ProgressSource.log,
    target: ProgressTarget(
      kind: ProgressEntityKind.task,
      id: transition.taskId,
      field: ProgressField.state,
    ),
    value: ProgressTaskState(transition.status),
  );
}
