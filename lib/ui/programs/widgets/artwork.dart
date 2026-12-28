import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/ui/core/theme/app_theme.dart';

/// A square picture, or [icon] while there is none. The name
/// beside it says what it is, so screen readers skip it.
class Artwork extends StatelessWidget {
  const Artwork({
    super.key,
    required this.url,
    required this.size,
    this.icon = Icons.radio,
  });

  /// In the bucket, or a file on the phone.
  final Uri? url;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final placeholder = ColoredBox(
      color: AppTheme.blue50,
      child: Icon(icon, size: size / 2, color: AppTheme.stationBlue),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: size,
        child: url == null
            ? placeholder
            : Image(
                // Covers are far larger than shown; keep only what is needed.
                image: ResizeImage(
                  url.isScheme('file')
                      ? FileImage(File.fromUri(url))
                      : NetworkImage(url.toString()) as ImageProvider,
                  width: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
                ),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : placeholder,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
