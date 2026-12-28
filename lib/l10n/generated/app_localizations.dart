import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// App name in the phone's app switcher.
  ///
  /// In en, this message translates to:
  /// **'Madhuban R2 Demo'**
  String get appTitle;

  /// Title of the list of programs.
  ///
  /// In en, this message translates to:
  /// **'Programs'**
  String get programsTitle;

  /// The catalogue was read, but lists no audio.
  ///
  /// In en, this message translates to:
  /// **'No recordings yet.'**
  String get programsEmpty;

  /// No network, and no list saved on the phone.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Connect to the internet to see the recordings.'**
  String get programsOffline;

  /// The bucket answered with no usable list, and none is saved on the phone.
  ///
  /// In en, this message translates to:
  /// **'The list of recordings can\'t be loaded right now.'**
  String get programsFailed;

  /// Line above the built-in sample list.
  ///
  /// In en, this message translates to:
  /// **'Sample list. No Cloudflare R2 address is set yet.'**
  String get programsNoteSample;

  /// Line above the list when the refresh found no network.
  ///
  /// In en, this message translates to:
  /// **'Offline: showing the saved list'**
  String get programsNoteOffline;

  /// Line above the list when the bucket gave no usable list.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh: showing the saved list'**
  String get programsNoteFailed;

  /// Button under an empty or error message.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// A recording's file size.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String fileSizeMegabytes(String size);

  /// Play button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// Pause button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// Skip back button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Back 15 seconds'**
  String get back15;

  /// Skip forward button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Forward 30 seconds'**
  String get forward30;

  /// Seek bar (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get position;

  /// In the player when a recording fails to load or stops with an error.
  ///
  /// In en, this message translates to:
  /// **'Can\'t play this recording. Check your connection, then tap Play.'**
  String get playFailed;

  /// When a recording went on air, with no time known.
  ///
  /// In en, this message translates to:
  /// **'Broadcast {date}'**
  String broadcastDate(DateTime date);

  /// When a recording went on air, India time.
  ///
  /// In en, this message translates to:
  /// **'Broadcast {date}, {time}'**
  String broadcastDateTime(DateTime date, DateTime time);

  /// Download button (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// Button while a recording downloads (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get downloadCancel;

  /// Button on a downloaded recording (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Delete download'**
  String get downloadDelete;

  /// Button after a failed download (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Try the download again'**
  String get downloadAgain;

  /// Under a recording that is on the phone.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloaded;

  /// Under a recording whose download failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download. Check your connection and free space.'**
  String get downloadFailed;

  /// Under a recording whose download starts once there is Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get downloadWaitingForWifi;

  /// Button that lets one download run without Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'Use mobile data'**
  String get downloadUseMobileData;

  /// Title of the question before deleting.
  ///
  /// In en, this message translates to:
  /// **'Delete download?'**
  String get downloadDeleteTitle;

  /// The question before deleting.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be removed from this phone. You can still play it online.'**
  String downloadDeleteBody(String title);

  /// The question before deleting a recording the station has taken out of its list.
  ///
  /// In en, this message translates to:
  /// **'“{title}” will be removed from this phone. The station no longer lists it, so you can\'t get it back.'**
  String downloadDeleteBodyUnlisted(String title);

  /// Button on a program or album. Not the station's social media.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get followProgram;

  /// Title of the list of followed programs and albums, the button that opens it, and the button that stops following one.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get followingTitle;

  /// Heading above the recordings of everything followed.
  ///
  /// In en, this message translates to:
  /// **'Latest recordings'**
  String get followingLatest;

  /// Choice beside Audio and Video: shows both.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get kindAll;

  /// Title of the listener's own recordings, and the button that opens it.
  ///
  /// In en, this message translates to:
  /// **'My library'**
  String get libraryTitle;

  /// On My library when it is empty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Follow a program, like a recording, or start listening to one.'**
  String get libraryEmpty;

  /// Heading above recordings started and not finished.
  ///
  /// In en, this message translates to:
  /// **'Continue listening'**
  String get libraryContinue;

  /// Heading above liked recordings.
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get libraryLiked;

  /// Button on a recording (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get like;

  /// Button on a liked recording (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Remove like'**
  String get unlike;

  /// Button that shares a recording (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// Button that offers speeds (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get speed;

  /// Title of the search, and the button that opens it.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// In the empty search field.
  ///
  /// In en, this message translates to:
  /// **'Title, topic, guest or date'**
  String get searchHint;

  /// Button that empties the search field.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get searchClear;

  /// Button after the recent searches.
  ///
  /// In en, this message translates to:
  /// **'Clear recent searches'**
  String get searchForget;

  /// When a search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing found. Try one word, or part of the name. English and Hindi letters both work.'**
  String get searchNothing;

  /// Above results that match only roughly.
  ///
  /// In en, this message translates to:
  /// **'No exact match. Showing close spellings.'**
  String get searchClose;

  /// Why a search result is shown.
  ///
  /// In en, this message translates to:
  /// **'Found in the guest or RJ'**
  String get searchFoundPerson;

  /// Why a search result is shown.
  ///
  /// In en, this message translates to:
  /// **'Found in the topic'**
  String get searchFoundTopic;

  /// Why a search result is shown.
  ///
  /// In en, this message translates to:
  /// **'Found in the description'**
  String get searchFoundDescription;

  /// Why a search result is shown.
  ///
  /// In en, this message translates to:
  /// **'Found in the days on air'**
  String get searchFoundDay;

  /// A place to search, and how much was found there.
  ///
  /// In en, this message translates to:
  /// **'{name} ({count})'**
  String searchScope(String name, int count);

  /// A playback speed, such as 1.5×.
  ///
  /// In en, this message translates to:
  /// **'{speed}×'**
  String speedTimes(double speed);

  /// Title of the list of downloads, and the button that opens it (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsTitle;

  /// On the Downloads screen when there are none.
  ///
  /// In en, this message translates to:
  /// **'No downloads yet. Tap the download button beside a recording to keep it on this phone.'**
  String get downloadsEmpty;

  /// Above the list of downloads: how many are finished and the space they take.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recording} other{{count} recordings}} · {size} MB of {limit} used'**
  String downloadsStorage(int count, String size, String limit);

  /// Before the choice of how much space downloads may take.
  ///
  /// In en, this message translates to:
  /// **'Storage limit'**
  String get downloadsLimit;

  /// A storage limit in megabytes.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String sizeMegabytes(int size);

  /// A storage limit in gigabytes.
  ///
  /// In en, this message translates to:
  /// **'{size} GB'**
  String sizeGigabytes(int size);

  /// Title when the storage limit stops a download.
  ///
  /// In en, this message translates to:
  /// **'Not enough room'**
  String get downloadsFullTitle;

  /// Text when the storage limit stops a download.
  ///
  /// In en, this message translates to:
  /// **'“{title}” doesn\'t fit in your {limit} limit for downloads. Delete a recording you have finished, or choose a higher limit on the Downloads screen.'**
  String downloadsFullBody(String title, String limit);

  /// Button that opens the Downloads screen.
  ///
  /// In en, this message translates to:
  /// **'Open Downloads'**
  String get downloadsOpen;

  /// Button that closes a message.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// In the player when a downloaded recording has played to the end.
  ///
  /// In en, this message translates to:
  /// **'You finished this recording. Delete it from this phone to free up space?'**
  String get finishedDeleteOffer;

  /// Switch on the Downloads screen.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get downloadsWifiOnly;

  /// Under the Wi-Fi switch.
  ///
  /// In en, this message translates to:
  /// **'Turn off to let new and waiting downloads use mobile data'**
  String get downloadsWifiOnlyHint;

  /// Name for a download whose details are not known.
  ///
  /// In en, this message translates to:
  /// **'Saved recording'**
  String get downloadUnknown;

  /// Button that closes the delete question.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// Button that deletes the download.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Name for recordings that belong to no program.
  ///
  /// In en, this message translates to:
  /// **'Other recordings'**
  String get programOther;

  /// How many recordings a program has.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No recordings yet} =1{1 recording} other{{count} recordings}}'**
  String recordingCount(int count);

  /// A program's usual time, India time.
  ///
  /// In en, this message translates to:
  /// **'On air at {time}'**
  String programTime(DateTime time);

  /// Marks an audio recording.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get audio;

  /// Marks a video recording.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get video;

  /// The full-screen video (screen readers).
  ///
  /// In en, this message translates to:
  /// **'Show or hide controls'**
  String get videoControls;

  /// A recording's place in its program.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String episodeNumber(int number);

  /// Who joined the RJ in a recording.
  ///
  /// In en, this message translates to:
  /// **'Guest: {name}'**
  String episodeGuest(String name);

  /// Heading for programs that belong to no group, below the groups.
  ///
  /// In en, this message translates to:
  /// **'More programs'**
  String get programsUngrouped;

  /// Title of the list of albums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get albumsTitle;

  /// Title above the Programs and Albums tabs.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get recordingsTitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
