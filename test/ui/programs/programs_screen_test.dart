import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radiomadhuban/app.dart';
import 'package:radiomadhuban/config/dependencies.dart';
import 'package:radiomadhuban/data/repositories/episode_repository.dart';
import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/domain/models/broadcast_time.dart';
import 'package:radiomadhuban/domain/models/episode.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';
import 'package:radiomadhuban/domain/models/episode_download.dart';
import 'package:radiomadhuban/domain/models/episode_playback.dart';
import 'package:radiomadhuban/domain/models/program.dart';
import 'package:radiomadhuban/domain/models/storage_limit.dart';
import 'package:radiomadhuban/ui/programs/widgets/artwork.dart';
import 'package:radiomadhuban/ui/programs/widgets/episode_row.dart';
import 'package:radiomadhuban/ui/programs/widgets/program_row.dart';
import 'package:radiomadhuban/ui/programs/widgets/video_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../testing/fakes/fake_catalog_source.dart';
import '../../../testing/fakes/fake_episode_audio_service.dart';
import '../../../testing/fakes/fake_episode_download_service.dart';
import '../../../testing/fakes/fake_episode_video_service.dart';
import '../../../testing/fakes/fake_saved_catalog_store.dart';
import '../../../testing/fakes/fake_share_service.dart';

/// An id with a slash and Hindi letters: both must survive the address.
const programId = 'जेपी/mak';

final longText = 'About this episode. ' * 20;

final catalog = EpisodeCatalog(
  [
    const Episode(
      id: 'v',
      title: 'A video',
      file: 'video/v.mp4',
      kind: EpisodeKind.video,
      programId: programId,
    ),
    const Episode(
      id: 'b',
      title: 'Name only',
      file: 'audio/b.mp3',
      programId: programId,
    ),
    Episode(
      id: 'a',
      title: 'First',
      file: 'audio/a.mp3',
      programId: programId,
      rj: 'Guest RJ',
      number: 12,
      guest: 'Dr. Visitor',
      description: longText,
      artwork: 'programs/jpmak/12.jpg',
      broadcastAt: BroadcastTime.tryParse('2019-03-16T09:00'),
      duration: const Duration(minutes: 30),
      sizeBytes: 28800000,
    ),
    const Episode(id: 'o', title: 'Loose', file: 'audio/o.mp3'),
  ],
  programs: [
    Program(
      id: programId,
      name: 'JPMAK',
      rj: 'Usual RJ',
      broadcastTime: DateTime.utc(2000, 1, 1, 9),
      artwork: 'programs/jpmak/cover.jpg',
    ),
  ],
);

/// The whole app, so these tests cover the route and providers too.
Future<void> open(
  WidgetTester tester, [
  EpisodeRepository? episodes,
  FakeEpisodeAudioService? audio,
  FakeEpisodeDownloadService? downloads,
  FakeEpisodeVideoService? video,
  FakeShareService? share,
]) async {
  await tester.pumpWidget(
    withDependencies(
      audio: audio ?? FakeEpisodeAudioService(),
      downloads: downloads ?? FakeEpisodeDownloadService(),
      video: video ?? FakeEpisodeVideoService(),
      baseUrl: audio == null ? null : Uri.parse('https://bucket.test/'),
      episodes: episodes,
      share: share ?? FakeShareService(),
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the app with [catalog] and taps the first program.
Future<void> openProgram(
  WidgetTester tester, [
  FakeEpisodeAudioService? audio,
  FakeEpisodeDownloadService? downloads,
  FakeEpisodeVideoService? video,
  FakeShareService? share,
]) async {
  await open(
    tester,
    EpisodeRepository(
      FakeCatalogSource(catalog),
      baseUrl: Uri.parse('https://bucket.test/'),
    ),
    audio ?? FakeEpisodeAudioService(),
    downloads,
    video,
    share,
  );
  await tester.tap(find.text('JPMAK'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('following a program gathers its recordings and videos', (
    tester,
  ) async {
    final audio = FakeEpisodeAudioService();
    final video = FakeEpisodeVideoService();
    await openProgram(tester, audio, null, video);
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(find.text('Follow'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('My library'));
    await tester.pumpAndSettle();
    expect(find.text('Latest recordings'), findsOneWidget);
    // The one with a date is the newest.
    expect(
      tester.widgetList<EpisodeRow>(find.byType(EpisodeRow)).first.episode.id,
      'a',
    );
    expect(find.text('Loose'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Video'));
    await tester.pumpAndSettle();
    expect(find.byType(EpisodeRow), findsOneWidget);
    await tester.tap(find.text('A video'));
    await tester.pumpAndSettle();
    expect(video.urls, [Uri.parse('https://bucket.test/video/v.mp4')]);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Latest recordings'), findsOneWidget);

    // To the program, its video, and all the way back.
    await tester.tap(find.byType(ProgramRow));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A video'));
    await tester.pumpAndSettle();
    expect(find.byType(VideoScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Following'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
    expect(find.byType(EpisodeRow), findsNothing);
  });

  testWidgets('speed, like, share and continue listening', (tester) async {
    final audio = FakeEpisodeAudioService();
    final share = FakeShareService();
    await openProgram(tester, audio, null, null, share);
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Playback speed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.5×'));
    await tester.pumpAndSettle();
    expect(audio.speed.value, 1.5);
    expect(find.text('1.5×'), findsOneWidget);
    await tester.tap(find.byTooltip('Like'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove like'), findsOneWidget);
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(
      share.shared.single.text,
      'First · JPMAK\nhttps://bucket.test/audio/a.mp3',
    );

    audio.places.value = {'gone': Duration.zero, 'b': Duration.zero};
    await audio.stop();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('My library'));
    await tester.pumpAndSettle();
    expect(
      [
        for (final row in tester.widgetList<EpisodeRow>(
          find.byType(EpisodeRow),
        ))
          row.episode.id,
      ],
      ['b', 'a'],
    );
    expect(find.text('Continue listening'), findsOneWidget);
    expect(find.text('Liked'), findsOneWidget);
  });

  testWidgets('search: results at once, by scope, and recent ones', (
    tester,
  ) async {
    final audio = FakeEpisodeAudioService();
    await open(
      tester,
      EpisodeRepository(FakeCatalogSource(catalog)),
      audio,
      FakeEpisodeDownloadService()
        ..set('b', const EpisodeDownload(DownloadStatus.downloaded)),
    );
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'visitor');
    await tester.pumpAndSettle();
    expect(find.text('Programs (1)'), findsOneWidget);
    expect(find.text('My library (0)'), findsOneWidget);
    expect(find.text('Found in the guest or RJ'), findsOneWidget);
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    expect(audio.urls.single.path, '/audio/a.mp3');

    await tester.enterText(find.byType(TextField), 'jpmak');
    await tester.pumpAndSettle();
    await tester.tap(find.text('My library (1)'));
    await tester.pumpAndSettle();
    expect(tester.widget<EpisodeRow>(find.byType(EpisodeRow)).episode.id, 'b');

    await tester.enterText(find.byType(TextField), 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing found'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'visitor'));
    await tester.pumpAndSettle();
    expect(find.text('Programs (1)'), findsOneWidget);
  });

  testWidgets('recordings in no program have no Follow button', (tester) async {
    await open(
      tester,
      EpisodeRepository(FakeCatalogSource(catalog)),
      FakeEpisodeAudioService(),
    );
    await tester.tap(find.text('Other recordings'));
    await tester.pumpAndSettle();
    expect(find.text('Loose'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
  });

  testWidgets('lists the programs, each with its RJ and count', (tester) async {
    await open(tester, EpisodeRepository(FakeCatalogSource(catalog)));
    expect(find.text('JPMAK'), findsOneWidget);
    expect(find.text('Usual RJ'), findsOneWidget);
    expect(find.text('3 recordings'), findsOneWidget);
    expect(find.text('Other recordings'), findsOneWidget);
    expect(find.text('First'), findsNothing);
    // No groups, so no headings.
    expect(find.text('More programs'), findsNothing);
  });

  testWidgets('programs stand under their group headings', (tester) async {
    Program program(String name, [String? group]) =>
        Program(id: name, name: name, group: group);
    await open(
      tester,
      EpisodeRepository(
        FakeCatalogSource(
          EpisodeCatalog(
            const [],
            programs: [
              program('JPMAK'),
              program('Suprabhat', 'Weekdays'),
              program('Hamrahi', 'Weekends'),
              program('Yuva Manch', 'weekdays '),
            ],
          ),
        ),
      ),
    );
    final order = [
      'Weekdays',
      'Suprabhat',
      'Yuva Manch',
      'Weekends',
      'Hamrahi',
      'More programs',
      'JPMAK',
    ];
    final tops = [
      for (final text in order) tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('No recordings yet'), findsWidgets);
  });

  testWidgets('albums open as folders from their own tab', (tester) async {
    final audio = FakeEpisodeAudioService();
    const album = Program(id: 'भजन/1', name: 'Bhajans', isAlbum: true);
    final files = [
      for (var i = 1; i <= 5000; i++)
        Episode(
          id: 'f$i',
          title: 'Song $i',
          file: 'Old/Bhajans/$i.mp3',
          albumId: album.id,
          number: i,
        ),
    ];
    await open(
      tester,
      EpisodeRepository(
        FakeCatalogSource(
          EpisodeCatalog(
            [...catalog.episodes, ...files],
            programs: catalog.programs,
            albums: const [album],
          ),
        ),
      ),
      audio,
    );
    expect(find.text('Bhajans'), findsNothing);
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.folder), findsOneWidget);
    expect(find.text('5000 recordings'), findsOneWidget);
    await tester.tap(find.text('Bhajans'));
    await tester.pumpAndSettle();
    // Only the rows on the screen are built.
    expect(find.byType(EpisodeRow).evaluate().length, lessThan(20));
    await tester.tap(find.text('Song 1'));
    await tester.pump();
    expect(audio.urls.single.path, '/Old/Bhajans/1.mp3');
    expect(audio.playback.value!.episode.programme, 'Bhajans');
    expect(find.byTooltip('Download'), findsWidgets);
    // Back stays on the Albums tab.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('5000 recordings'), findsOneWidget);
  });

  testWidgets('a program lists its recordings, and Back returns', (
    tester,
  ) async {
    await openProgram(tester);
    expect(find.text('On air at 9:00 AM'), findsOneWidget);
    // Named once at the top; a row names only another RJ.
    expect(find.text('Usual RJ'), findsOneWidget);
    expect(find.text('Episode 12 · Guest RJ'), findsOneWidget);
    expect(find.text('Guest: Dr. Visitor'), findsOneWidget);
    // Its own thumbnail; the others and the header have the program's.
    expect(
      tester
          .widgetList<Artwork>(find.byType(Artwork))
          .map((artwork) => artwork.url!.pathSegments.last)
          .toList(),
      ['cover.jpg', '12.jpg', 'cover.jpg', 'cover.jpg'],
    );
    expect(find.text('Broadcast 16 Mar 2019, 9:00 AM'), findsOneWidget);
    expect(find.textContaining('Audio · 30:00 · 28.8 MB'), findsOneWidget);
    expect(find.textContaining('Video'), findsOneWidget);
    expect(find.text('Loose'), findsNothing);
    final short = tester.getSize(find.text(longText)).height;
    await tester.tap(find.text(longText));
    await tester.pump();
    expect(tester.getSize(find.text(longText)).height, greaterThan(short));
    // The one with a date is the newest.
    expect(
      tester.getTopLeft(find.text('First')).dy,
      lessThan(tester.getTopLeft(find.text('A video')).dy),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Other recordings'), findsOneWidget);
  });

  testWidgets('a video opens its own page and pauses the audio', (
    tester,
  ) async {
    final audio = FakeEpisodeAudioService();
    final downloads = FakeEpisodeDownloadService();
    final video = FakeEpisodeVideoService();
    await openProgram(tester, audio, downloads, video);
    await tester.tap(find.text('First'));
    await tester.pump();
    await tester.ensureVisible(find.text('A video'));
    await tester.pump();
    await tester.tap(find.text('A video'));
    await tester.pumpAndSettle();
    expect(video.urls, [Uri.parse('https://bucket.test/video/v.mp4')]);
    expect(audio.playback.value!.status, EpisodeStatus.paused);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(video.playback.value!.status, EpisodeStatus.paused);

    // Sideways, a tap on the picture hides the controls.
    tester.view.physicalSize = const Size(640, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play'), findsOneWidget);
    await tester.tapAt(const Offset(320, 120));
    await tester.pump();
    expect(find.byTooltip('Play'), findsNothing);
    video.set(EpisodeStatus.failed);
    await tester.pump();
    expect(find.textContaining("Can't play this recording"), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(video.playback.value, isNull);

    // Downloaded, it plays from the phone.
    tester.view.reset();
    await tester.pumpAndSettle();
    final file = Uri.file('/phone/v.mp4');
    downloads.set('v', EpisodeDownload(DownloadStatus.downloaded, file: file));
    await tester.pump();
    await tester.ensureVisible(find.text('A video'));
    await tester.pump();
    await tester.tap(find.text('A video'));
    await tester.pumpAndSettle();
    expect(video.urls.last, file);
  });

  testWidgets('with no R2 address, shows the sample list and says so', (
    tester,
  ) async {
    await open(tester);
    expect(find.textContaining('Sample list'), findsOneWidget);
    await tester.tap(find.text('Sample program A'));
    await tester.pumpAndSettle();
    expect(find.text('Sample recording 1'), findsOneWidget);
    expect(find.text('नमूना रिकॉर्डिंग 2'), findsOneWidget);
    expect(find.byTooltip('Play'), findsNothing);
    expect(find.byTooltip('Download'), findsNothing);
  });

  testWidgets('offline with a saved list shows it with a note', (tester) async {
    await open(
      tester,
      EpisodeRepository(
        FakeCatalogSource(),
        saved: FakeSavedCatalogStore(catalog),
      ),
    );
    expect(find.text('JPMAK'), findsOneWidget);
    expect(find.text('Offline: showing the saved list'), findsOneWidget);
  });

  testWidgets('offline with nothing saved: Try again loads the list', (
    tester,
  ) async {
    final source = FakeCatalogSource();
    await open(tester, EpisodeRepository(source));
    expect(find.textContaining("You're offline"), findsOneWidget);
    source.result = CatalogDownloaded(catalog);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('JPMAK'), findsOneWidget);
  });

  testWidgets('a broken bucket and an empty list each say so', (tester) async {
    final source = FakeCatalogSource()..result = const CatalogRejected();
    await open(tester, EpisodeRepository(source));
    expect(find.textContaining("can't be loaded"), findsOneWidget);
    source.result = const CatalogDownloaded(EpisodeCatalog([]));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No recordings yet.'), findsOneWidget);
  });

  testWidgets('pulling down refreshes', (tester) async {
    final source = FakeCatalogSource(catalog);
    await open(tester, EpisodeRepository(source));
    await tester.fling(find.text('JPMAK'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(source.downloadCalls, 2);
  });

  testWidgets('a row plays and pauses, and the player follows', (tester) async {
    final audio = FakeEpisodeAudioService();
    await openProgram(tester, audio);
    expect(find.byType(Slider), findsNothing);
    await tester.tap(find.text('First'));
    await tester.pump();
    expect(audio.urls, [Uri.parse('https://bucket.test/audio/a.mp3')]);
    // The row's button and the player's.
    expect(find.byTooltip('Pause'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Pause').last);
    await tester.pump();
    expect(audio.playback.value!.status, EpisodeStatus.paused);
    expect(find.byTooltip('Pause'), findsNothing);
  });

  testWidgets('the seek bar moves the audio only on release', (tester) async {
    final audio = FakeEpisodeAudioService();
    await openProgram(tester, audio);
    await tester.tap(find.text('First'));
    await tester.pump();
    final drag = await tester.startGesture(
      tester.getCenter(find.byType(Slider)),
    );
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(audio.position.value, Duration.zero);
    await drag.up();
    await tester.pump();
    expect(audio.position.value, greaterThan(const Duration(minutes: 15)));
  });

  testWidgets('a recording that fails says so and offers Play', (tester) async {
    final audio = FakeEpisodeAudioService();
    await openProgram(tester, audio);
    await tester.tap(find.text('Name only'));
    audio.set(EpisodeStatus.failed);
    await tester.pump();
    expect(find.textContaining("Can't play this recording"), findsOneWidget);
    expect(find.byTooltip('Pause'), findsNothing);
  });

  testWidgets('download, cancel, then delete after asking', (tester) async {
    final audio = FakeEpisodeAudioService();
    final downloads = FakeEpisodeDownloadService();
    await openProgram(tester, audio, downloads);
    await tester.tap(find.byTooltip('Download').first);
    await tester.pump();
    expect(downloads.urls, [Uri.parse('https://bucket.test/audio/a.mp3')]);
    await tester.tap(find.byTooltip('Cancel download'));
    await tester.pump();
    expect(find.byTooltip('Download'), findsNWidgets(3));

    final file = Uri.file('/phone/a.mp3');
    downloads.set('a', EpisodeDownload(DownloadStatus.downloaded, file: file));
    await tester.pump();
    expect(find.text('Downloaded'), findsOneWidget);
    // Plays the file on the phone, not the bucket's.
    await tester.tap(find.text('First'));
    await tester.pump();
    expect(audio.urls, [file]);

    await tester.tap(find.byTooltip('Delete download').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(find.text('Downloaded'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete download').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Downloaded'), findsNothing);
    expect(audio.playback.value, isNull);
  });

  testWidgets('with no room, says so and opens Downloads', (tester) async {
    final downloads = FakeEpisodeDownloadService()..full = true;
    await openProgram(tester, FakeEpisodeAudioService(), downloads);
    await tester.tap(find.byTooltip('Download').first);
    await tester.pumpAndSettle();
    expect(find.text('Not enough room'), findsOneWidget);
    expect(find.textContaining('your 1 GB limit'), findsOneWidget);
    await tester.tap(find.text('Open Downloads'));
    await tester.pumpAndSettle();
    expect(find.text('Storage limit'), findsOneWidget);
    // Back to the program, not to the first screen.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Name only'), findsOneWidget);
  });

  testWidgets('a finished download is offered for deletion', (tester) async {
    final file = Uri.file('/phone/a.mp3');
    final done = EpisodeDownload(DownloadStatus.downloaded, file: file);
    final audio = FakeEpisodeAudioService();
    final downloads = FakeEpisodeDownloadService()
      ..set('a', done)
      ..set('b', done);
    final offer = find.textContaining('You finished this recording');
    await openProgram(tester, audio, downloads);
    await tester.tap(find.text('First'));
    await tester.pump();
    expect(offer, findsNothing);
    audio.set(EpisodeStatus.completed);
    await tester.pump();
    expect(offer, findsOneWidget);
    await tester.tap(find.text('Keep'));
    await tester.pump();
    expect(offer, findsNothing);
    expect(downloads.downloads.value, contains('a'));

    await tester.ensureVisible(find.text('Name only', skipOffstage: false));
    await tester.pump();
    await tester.tap(find.text('Name only'));
    await tester.pump();
    audio.set(EpisodeStatus.completed);
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(downloads.downloads.value.keys, ['a']);
    expect(audio.playback.value, isNull);

    // Only streamed, so there is nothing to delete.
    await tester.ensureVisible(find.text('Name only', skipOffstage: false));
    await tester.pump();
    await tester.tap(find.text('Name only'));
    await tester.pump();
    audio.set(EpisodeStatus.completed);
    await tester.pump();
    expect(offer, findsNothing);
  });

  testWidgets('waiting for Wi-Fi offers mobile data', (tester) async {
    final downloads = FakeEpisodeDownloadService()
      ..set('a', const EpisodeDownload(DownloadStatus.waitingForWifi));
    await openProgram(tester, FakeEpisodeAudioService(), downloads);
    expect(find.text('Waiting for Wi-Fi'), findsOneWidget);
    await tester.tap(find.text('Use mobile data'));
    await tester.pump();
    expect(find.text('Waiting for Wi-Fi'), findsNothing);
    expect(find.byTooltip('Cancel download'), findsOneWidget);
  });

  testWidgets('no download button when the station has not cleared it', (
    tester,
  ) async {
    const kept = Episode(
      id: 'k',
      title: 'Kept back',
      file: 'k.mp3',
      downloadable: false,
    );
    final downloads = FakeEpisodeDownloadService();
    await open(
      tester,
      EpisodeRepository(FakeCatalogSource(const EpisodeCatalog([kept]))),
      FakeEpisodeAudioService(),
      downloads,
    );
    await tester.tap(find.text('Other recordings'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Download'), findsNothing);
    // Withdrawn after it was downloaded: it can still be deleted.
    downloads.set('k', const EpisodeDownload(DownloadStatus.downloaded));
    await tester.pump();
    expect(find.byTooltip('Delete download'), findsOneWidget);
  });

  testWidgets('fits a small phone at 200% text size', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final audio = FakeEpisodeAudioService();
    final downloads = FakeEpisodeDownloadService()
      ..set('a', const EpisodeDownload(DownloadStatus.waitingForWifi));
    await openProgram(tester, audio, downloads);
    await tester.scrollUntilVisible(find.byTooltip('Play').first, 100);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play').first);
    audio.set(EpisodeStatus.failed);
    await tester.pump();
    expect(tester.takeException(), isNull);
    // The player leaves room for the list.
    expect(tester.getSize(find.byType(ListView)).height, greaterThan(100));
    await tester.scrollUntilVisible(find.text('A video'), 80);
    await tester.pumpAndSettle();
    await tester.tap(find.text('A video'));
    await tester.pumpAndSettle();
    expect(find.byType(VideoScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Downloads screen', () {
    const withdrawn = Episode(
      id: 'gone',
      title: 'Withdrawn talk',
      file: 'gone.mp3',
      programme: 'Old program',
    );
    final file = Uri.file('/phone/gone.mp3');

    EpisodeDownload finished(Episode? episode, int sizeBytes) =>
        EpisodeDownload(
          DownloadStatus.downloaded,
          file: file,
          sizeBytes: sizeBytes,
          episode: episode,
        );

    Future<void> openDownloads(
      WidgetTester tester,
      FakeEpisodeDownloadService downloads, {
      FakeEpisodeAudioService? audio,
      FakeEpisodeVideoService? video,
      CatalogDownload? answer,
    }) async {
      final source = FakeCatalogSource(catalog);
      if (answer != null) source.result = answer;
      await open(
        tester,
        EpisodeRepository(source, baseUrl: Uri.parse('https://bucket.test/')),
        audio ?? FakeEpisodeAudioService(),
        downloads,
        video,
      );
      await tester.tap(find.byTooltip('Downloads'));
      await tester.pumpAndSettle();
    }

    testWidgets('empty, it says how to fill it', (tester) async {
      await openDownloads(tester, FakeEpisodeDownloadService());
      expect(find.textContaining('No downloads yet'), findsOneWidget);
      expect(find.textContaining(' used'), findsNothing);
    });

    testWidgets('lists all with sizes and the total, unfinished first', (
      tester,
    ) async {
      final downloads = FakeEpisodeDownloadService()
        ..set('gone', finished(withdrawn, 10000000))
        ..set('b', finished(null, 5500000))
        ..set(
          'o',
          const EpisodeDownload(DownloadStatus.running, progress: 0.5),
        );
      await openDownloads(tester, downloads);
      expect(find.text('2 recordings · 15.5 MB of 1 GB used'), findsOneWidget);
      expect(find.textContaining('10.0 MB'), findsOneWidget);
      expect(find.text('Old program'), findsOneWidget);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Loose'), lessThan(top('Name only')));
      expect(top('Name only'), lessThan(top('Withdrawn talk')));
    });

    testWidgets('offline with no list, plays and deletes a recording', (
      tester,
    ) async {
      final audio = FakeEpisodeAudioService();
      final downloads = FakeEpisodeDownloadService()
        ..set('gone', finished(withdrawn, 1000000));
      await openDownloads(
        tester,
        downloads,
        audio: audio,
        answer: const CatalogUnreachable(),
      );
      await tester.tap(find.byTooltip('Play'));
      await tester.pumpAndSettle();
      expect(audio.urls, [file]);
      await tester.tap(find.byTooltip('Delete download').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Withdrawn talk'), findsNothing);
      expect(find.textContaining('No downloads yet'), findsOneWidget);
      expect(audio.playback.value, isNull);
    });

    testWidgets("says so when a deleted recording can't come back", (
      tester,
    ) async {
      final downloads = FakeEpisodeDownloadService()
        ..set('gone', finished(withdrawn, 1000000));
      await openDownloads(tester, downloads);
      await tester.tap(find.byTooltip('Delete download'));
      await tester.pumpAndSettle();
      expect(find.textContaining('no longer lists it'), findsOneWidget);
    });

    testWidgets('one with no details has a name and can be deleted', (
      tester,
    ) async {
      final downloads = FakeEpisodeDownloadService()
        ..set('unknown', finished(null, 1000000));
      await openDownloads(tester, downloads);
      expect(find.text('Saved recording'), findsOneWidget);
      expect(find.byTooltip('Delete download'), findsOneWidget);
    });

    testWidgets('plays a withdrawn video from the phone', (tester) async {
      final video = FakeEpisodeVideoService();
      final downloads = FakeEpisodeDownloadService()
        ..set(
          'x/1',
          finished(
            const Episode(
              id: 'x/1',
              title: 'Old video',
              file: 'x.mp4',
              kind: EpisodeKind.video,
            ),
            1000000,
          ),
        );
      await openDownloads(tester, downloads, video: video);
      await tester.tap(find.text('Old video'));
      await tester.pumpAndSettle();
      expect(find.byType(VideoScreen), findsOneWidget);
      expect(video.urls, [file]);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Old video'), findsOneWidget);
    });

    testWidgets('the Wi-Fi switch changes the setting', (tester) async {
      final downloads = FakeEpisodeDownloadService();
      await openDownloads(tester, downloads);
      await tester.tap(find.text('Download on Wi-Fi only'));
      await tester.pumpAndSettle();
      expect(downloads.wifiOnly.value, isFalse);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    });

    testWidgets('can show only the downloaded videos', (tester) async {
      const clip = Episode(
        id: 'clip',
        title: 'Saved clip',
        file: 'clip.mp4',
        kind: EpisodeKind.video,
      );
      final downloads = FakeEpisodeDownloadService()
        ..set('clip', finished(clip, 90000000));
      await openDownloads(tester, downloads);
      expect(find.byType(ChoiceChip), findsNothing);
      downloads.set('gone', finished(withdrawn, 10000000));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Video'));
      await tester.pumpAndSettle();
      expect(find.text('Saved clip'), findsOneWidget);
      expect(find.text('Withdrawn talk'), findsNothing);
      // The total still counts everything.
      expect(find.textContaining('2 recordings · 100.0 MB'), findsOneWidget);

      // Nothing left to choose between, so the other one shows again.
      downloads.set('clip', null);
      await tester.pumpAndSettle();
      expect(find.text('Withdrawn talk'), findsOneWidget);
    });

    testWidgets('the storage limit can be changed', (tester) async {
      final downloads = FakeEpisodeDownloadService();
      await openDownloads(tester, downloads);
      await tester.tap(find.text('1 GB'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('500 MB').last);
      await tester.pumpAndSettle();
      expect(downloads.storageLimit.value, StorageLimit.mb500);
    });

    testWidgets("doesn't offer to delete one that can't come back", (
      tester,
    ) async {
      final audio = FakeEpisodeAudioService();
      final downloads = FakeEpisodeDownloadService()
        ..set('gone', finished(withdrawn, 1000000));
      await openDownloads(tester, downloads, audio: audio);
      await tester.tap(find.text('Withdrawn talk'));
      await tester.pump();
      audio.set(EpisodeStatus.completed);
      await tester.pump();
      expect(find.textContaining('You finished'), findsNothing);
    });

    testWidgets('fits a small phone at 200% text size', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final downloads = FakeEpisodeDownloadService()
        ..set('a', const EpisodeDownload(DownloadStatus.waitingForWifi))
        ..set('gone', finished(withdrawn, 1000000));
      await openDownloads(tester, downloads);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Withdrawn talk'), 80);
      expect(tester.takeException(), isNull);
    });
  });
}
