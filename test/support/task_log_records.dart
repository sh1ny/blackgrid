import 'dart:convert';

Map<String, Object?> taskNotification(
  String taskId,
  String messageId, {
  int type = 10,
}) => {
  'type': 'new_message',
  'eventId': 'wire-$messageId',
  'dialogId': 'synthetic-trader',
  'message': {
    '_id': messageId,
    'uid': 'synthetic-trader',
    'type': type,
    'text': 'quest started',
    'templateId': '$taskId template',
  },
};

String backendNotification(String time, String body) =>
    '$time|1.3.0.0.48484|Info|backend|WebSocketSharp - message received: '
    'NOTIFICATION synthetic-envelope new_message $body\n';

String backendTask(
  String time,
  String taskId,
  String messageId, {
  int type = 10,
}) => backendNotification(
  time,
  jsonEncode([taskNotification(taskId, messageId, type: type)]),
);

String pushTask(
  String time,
  String taskId,
  String messageId, {
  int type = 10,
}) =>
    '$time|1.3.0.0.48484|Info|push-notifications|Got notification | ChatMessageReceived\n'
    '${const JsonEncoder.withIndent('  ').convert(taskNotification(taskId, messageId, type: type))}\n';
