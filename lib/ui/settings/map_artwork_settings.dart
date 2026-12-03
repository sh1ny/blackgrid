import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../application/runtime_map_artwork_controller.dart';
import '../../domain/settings.dart' show supportedMaps;
import '../../maps/runtime_artwork_install.dart';
import '../../maps/runtime_artwork_store.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import '../labels.dart';
import 'settings_row.dart';

/// The hosts shown before either explicit artwork download action.
const mapArtworkHosts = 'Map artwork downloads from tarkov.dev and GitHub.';

/// The artwork action and independent progress and availability of each map.
class MapArtworkSettings extends StatelessWidget {
  const MapArtworkSettings({super.key, required this.artwork});

  final RuntimeMapArtworkController artwork;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: artwork,
    builder: (context, _) {
      final ember = context.ember;
      final statusStyle = EmberType.label.copyWith(color: ember.inkSecondary);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsRow(
            name: 'Map artwork',
            explanation: mapArtworkHosts,
            message: artwork.message,
            trailing: FilledButton(
              onPressed: artwork.installing
                  ? null
                  : () => unawaited(artwork.install()),
              child: Text(
                artwork.installing
                    ? 'Downloading maps…'
                    : artwork.canRetry
                    ? 'Retry download'
                    : 'Download maps',
              ),
            ),
          ),
          for (final id in supportedMaps) _mapRow(id, statusStyle),
        ],
      );
    },
  );

  Widget _mapRow(String id, TextStyle statusStyle) {
    final availability = artwork.availabilityFor(id);
    final progress = artwork.progressFor(id);
    final label = switch (availability) {
      RuntimeArtworkAvailability.current => 'Downloaded map available',
      RuntimeArtworkAvailability.earlier => 'Earlier download available',
      RuntimeArtworkAvailability.unavailable =>
        artwork.checkingSaved(id)
            ? 'Checking saved artwork…'
            : 'Map unavailable',
    };
    final status = switch (progress?.stage) {
      RuntimeArtworkStage.queued => 'Queued',
      RuntimeArtworkStage.downloading => 'Downloading…',
      RuntimeArtworkStage.preparing => 'Preparing…',
      RuntimeArtworkStage.ready => 'Ready',
      RuntimeArtworkStage.failed => 'Download failed',
      null => null,
    };
    final usable = availability != RuntimeArtworkAvailability.unavailable;
    final message =
        progress?.message ??
        (artwork.rejectedLocal(id)
            ? 'Saved artwork did not pass verification.'
            : null);
    return SettingsRow(
      key: ValueKey('map-artwork-$id'),
      name: mapLabel(id),
      explanation: progress?.stage == RuntimeArtworkStage.failed && usable
          ? 'Previous map still available'
          : label,
      trailing: status == null
          ? const SizedBox.shrink()
          : Text(status, style: statusStyle),
      message: message,
    );
  }
}
