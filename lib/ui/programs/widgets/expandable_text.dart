import 'package:material_ui/material_ui.dart';

/// Two lines of a longer text; a tap shows all of it, or two lines again.
/// Screen readers always get the whole text.
class ExpandableText extends StatefulWidget {
  const ExpandableText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => setState(() => _expanded = !_expanded),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          widget.text,
          style: widget.style,
          maxLines: _expanded ? null : 2,
          overflow: _expanded ? null : TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
