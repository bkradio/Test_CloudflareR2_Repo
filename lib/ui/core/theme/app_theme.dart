import 'package:material_ui/material_ui.dart';

/// Design tokens. The colours and font are the main app's, under the same
/// names; at the move only the `episode…` styles are new there.
abstract final class AppTheme {
  /// Station blue.
  static const stationBlue = Color(0xFF325BA7);
  static const blue50 = Color(0xFFEEF2FA);

  /// Secondary text and dividers.
  static const grey = Color(0xFF5F6368);
  static const divider = Color(0xFFE3E6EC);

  /// UI font (bundled).
  static const fontFamily = 'MerriweatherSans';

  /// A program's name on its page.
  static const programTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: Color(0xFF1F2937),
  );

  /// `Weekdays` and other headings between programs.
  static const programGroup = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: stationBlue,
  );

  /// A program's or recording's name in a list.
  static const episodeTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: Color(0xFF1F2937),
  );

  /// Programme, RJ, length and size under the name.
  static const episodeDetail = TextStyle(fontSize: 13, color: grey);

  /// The line above the list: sample, offline or not refreshed.
  static const episodeNote = TextStyle(fontSize: 13, color: stationBlue);

  /// The recording's name in the player at the bottom.
  static const playerTitle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: Color(0xFF1F2937),
  );

  /// Times beside the seek bar.
  static const playerTime = TextStyle(fontSize: 12, color: grey);

  /// "Can't play this recording". 4.5:1 or more on [blue50].
  static const playerError = TextStyle(fontSize: 13, color: Color(0xFFC5221F));

  /// Empty and error messages in the middle of a screen.
  static const message = TextStyle(fontSize: 15, color: grey);

  static ThemeData get light => ThemeData(
    colorSchemeSeed: stationBlue,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: stationBlue,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w700,
        fontSize: 17,
        color: stationBlue,
      ),
    ),
  );
}
