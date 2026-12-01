import 'dart:convert';

import 'package:targrid/data/quest_corrections.dart';

QuestCorrectionFile questCorrectionsFixture({
  List<Map<String, Object?>> corrections = const [],
  List<Map<String, Object?>> retired = const [],
}) => QuestCorrectionFile.decode(
  utf8.encode(
    jsonEncode({
      'formatVersion': 1,
      'corrections': corrections,
      'retired': retired,
    }),
  ),
);
