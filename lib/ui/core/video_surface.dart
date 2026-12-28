import 'package:flutter/widgets.dart';

/// Draws the open video. `dependencies.dart` provides it, so screens can
/// show a plugin's picture without importing the plugin or its service.
class VideoSurface {
  const VideoSurface(this.build);

  final Widget Function() build;
}
