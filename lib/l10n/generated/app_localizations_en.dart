// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Madhuban R2 Demo';

  @override
  String get programsTitle => 'Programs';

  @override
  String get programsEmpty => 'No recordings yet.';

  @override
  String get programsOffline =>
      'You\'re offline. Connect to the internet to see the recordings.';

  @override
  String get programsFailed =>
      'The list of recordings can\'t be loaded right now.';

  @override
  String get programsNoteSample =>
      'Sample list. No Cloudflare R2 address is set yet.';

  @override
  String get programsNoteOffline => 'Offline: showing the saved list';

  @override
  String get programsNoteFailed => 'Couldn\'t refresh: showing the saved list';

  @override
  String get tryAgain => 'Try again';

  @override
  String fileSizeMegabytes(String size) {
    return '$size MB';
  }

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get back15 => 'Back 15 seconds';

  @override
  String get forward30 => 'Forward 30 seconds';

  @override
  String get position => 'Position';

  @override
  String get playFailed =>
      'Can\'t play this recording. Check your connection, then tap Play.';

  @override
  String broadcastDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat(
      'd MMM y',
      localeName,
    );
    final String dateString = dateDateFormat.format(date);

    return 'Broadcast $dateString';
  }

  @override
  String broadcastDateTime(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat(
      'd MMM y',
      localeName,
    );
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat(
      'h:mm a',
      localeName,
    );
    final String timeString = timeDateFormat.format(time);

    return 'Broadcast $dateString, $timeString';
  }

  @override
  String get download => 'Download';

  @override
  String get downloadCancel => 'Cancel download';

  @override
  String get downloadDelete => 'Delete download';

  @override
  String get downloadAgain => 'Try the download again';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get downloadFailed =>
      'Couldn\'t download. Check your connection and free space.';

  @override
  String get downloadWaitingForWifi => 'Waiting for Wi-Fi';

  @override
  String get downloadUseMobileData => 'Use mobile data';

  @override
  String get downloadDeleteTitle => 'Delete download?';

  @override
  String downloadDeleteBody(String title) {
    return '“$title” will be removed from this phone. You can still play it online.';
  }

  @override
  String downloadDeleteBodyUnlisted(String title) {
    return '“$title” will be removed from this phone. The station no longer lists it, so you can\'t get it back.';
  }

  @override
  String get followProgram => 'Follow';

  @override
  String get followingTitle => 'Following';

  @override
  String get followingLatest => 'Latest recordings';

  @override
  String get kindAll => 'All';

  @override
  String get libraryTitle => 'My library';

  @override
  String get libraryEmpty =>
      'Nothing here yet. Follow a program, like a recording, or start listening to one.';

  @override
  String get libraryContinue => 'Continue listening';

  @override
  String get libraryLiked => 'Liked';

  @override
  String get like => 'Like';

  @override
  String get unlike => 'Remove like';

  @override
  String get share => 'Share';

  @override
  String get speed => 'Playback speed';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchHint => 'Title, topic, guest or date';

  @override
  String get searchClear => 'Clear search';

  @override
  String get searchForget => 'Clear recent searches';

  @override
  String get searchNothing =>
      'Nothing found. Try one word, or part of the name. English and Hindi letters both work.';

  @override
  String get searchClose => 'No exact match. Showing close spellings.';

  @override
  String get searchFoundPerson => 'Found in the guest or RJ';

  @override
  String get searchFoundTopic => 'Found in the topic';

  @override
  String get searchFoundDescription => 'Found in the description';

  @override
  String get searchFoundDay => 'Found in the days on air';

  @override
  String searchScope(String name, int count) {
    return '$name ($count)';
  }

  @override
  String speedTimes(double speed) {
    final intl.NumberFormat speedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String speedString = speedNumberFormat.format(speed);

    return '$speedString×';
  }

  @override
  String get downloadsTitle => 'Downloads';

  @override
  String get downloadsEmpty =>
      'No downloads yet. Tap the download button beside a recording to keep it on this phone.';

  @override
  String downloadsStorage(int count, String size, String limit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recordings',
      one: '1 recording',
    );
    return '$_temp0 · $size MB of $limit used';
  }

  @override
  String get downloadsLimit => 'Storage limit';

  @override
  String sizeMegabytes(int size) {
    return '$size MB';
  }

  @override
  String sizeGigabytes(int size) {
    return '$size GB';
  }

  @override
  String get downloadsFullTitle => 'Not enough room';

  @override
  String downloadsFullBody(String title, String limit) {
    return '“$title” doesn\'t fit in your $limit limit for downloads. Delete a recording you have finished, or choose a higher limit on the Downloads screen.';
  }

  @override
  String get downloadsOpen => 'Open Downloads';

  @override
  String get ok => 'OK';

  @override
  String get finishedDeleteOffer =>
      'You finished this recording. Delete it from this phone to free up space?';

  @override
  String get downloadsWifiOnly => 'Download on Wi-Fi only';

  @override
  String get downloadsWifiOnlyHint =>
      'Turn off to let new and waiting downloads use mobile data';

  @override
  String get downloadUnknown => 'Saved recording';

  @override
  String get keep => 'Keep';

  @override
  String get delete => 'Delete';

  @override
  String get programOther => 'Other recordings';

  @override
  String recordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recordings',
      one: '1 recording',
      zero: 'No recordings yet',
    );
    return '$_temp0';
  }

  @override
  String programTime(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat(
      'h:mm a',
      localeName,
    );
    final String timeString = timeDateFormat.format(time);

    return 'On air at $timeString';
  }

  @override
  String get audio => 'Audio';

  @override
  String get video => 'Video';

  @override
  String get videoControls => 'Show or hide controls';

  @override
  String episodeNumber(int number) {
    return 'Episode $number';
  }

  @override
  String episodeGuest(String name) {
    return 'Guest: $name';
  }

  @override
  String get programsUngrouped => 'More programs';

  @override
  String get albumsTitle => 'Albums';

  @override
  String get recordingsTitle => 'Recordings';
}
