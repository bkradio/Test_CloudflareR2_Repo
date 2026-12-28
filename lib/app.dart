import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:radiomadhuban/l10n/generated/app_localizations.dart';
import 'package:radiomadhuban/routing/router.dart';
import 'package:radiomadhuban/ui/core/theme/app_theme.dart';

/// The app shell: theme, text and the route table. Needs the providers
/// from `withDependencies` above it.
///
/// Screens and their ViewModels are built in `lib/routing/`.
class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  // Made once: a new router on each build would reset the screen stack.
  late final GoRouter _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _router,
    );
  }
}
