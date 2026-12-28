import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/ui/core/formatting/episode_text.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';

/// Elapsed time, a slider and the length, for audio and video.
class SeekBar extends StatefulWidget {
  const SeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.onSeek,
  });

  final ValueListenable<Duration> position;

  /// Null while unknown; then only the elapsed time shows.
  final Duration? duration;
  final ValueChanged<Duration> onSeek;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  /// Seconds under the finger while dragging. The recording moves on release.
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final duration = widget.duration;
    final end = (duration?.inMilliseconds ?? 0) / 1000;
    return ValueListenableBuilder(
      valueListenable: widget.position,
      builder: (context, position, _) {
        final seconds = (_dragged ?? position.inMilliseconds / 1000).clamp(
          0.0,
          end > 0 ? end : double.infinity,
        );
        String text(double value) =>
            durationText(Duration(seconds: value.floor()));
        return Row(
          children: [
            Text(text(seconds), style: AppTheme.playerTime),
            Expanded(
              child: Semantics(
                label: AppLocalizations.of(context).position,
                child: Slider(
                  value: end > 0 ? seconds : 0,
                  max: end > 0 ? end : 1,
                  semanticFormatterCallback: text,
                  onChanged: end > 0
                      ? (value) => setState(() => _dragged = value)
                      : null,
                  onChangeEnd: (value) {
                    setState(() => _dragged = null);
                    widget.onSeek(
                      Duration(milliseconds: (value * 1000).round()),
                    );
                  },
                ),
              ),
            ),
            if (duration != null)
              Text(durationText(duration), style: AppTheme.playerTime),
          ],
        );
      },
    );
  }
}
