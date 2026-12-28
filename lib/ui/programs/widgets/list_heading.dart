import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/ui/core/theme/app_theme.dart';

/// The name of a part of a list.
class ListHeading extends StatelessWidget {
  const ListHeading(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(name, style: AppTheme.programGroup),
      ),
    );
  }
}
