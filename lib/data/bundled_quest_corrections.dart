import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show rootBundle;

import 'quest_corrections.dart';

/// Loads and validates the quest corrections packaged with the app.
Future<QuestCorrectionFile> loadBundledQuestCorrections() async {
  try {
    final data = await rootBundle.load(questCorrectionsAsset);
    return QuestCorrectionFile.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  } on FlutterError {
    throw const FormatException(
      'The bundled corrections file could not be read.',
    );
  }
}
