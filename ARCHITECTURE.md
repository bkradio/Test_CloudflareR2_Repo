# Architecture

The same as the main Radio Madhuban app: Flutter's MVVM layers, with Provider
handing repositories down the widget tree.

```
View  ->  ViewModel  ->  Repository  ->  Service  ->  R2, disk, plugins
```

| Folder | Job |
|---|---|
| `lib/ui/<feature>/widgets/` | Views: draw the ViewModel's state, no logic |
| `lib/ui/<feature>/view_models/` | `ChangeNotifier`s: screen state and actions |
| `lib/data/repositories/` | The single source of truth for one area |
| `lib/data/services/<area>/` | The only code that touches a plugin, the network or the disk |
| `lib/domain/models/` | Plain immutable data |
| `lib/domain/search/` | The search: plain Dart, no plugins |
| `lib/config/` | The R2 address, and `dependencies.dart`, the one Provider list |
| `lib/routing/` | The route table |
| `testing/fakes/` | One fake per service |

## Dependency rules

`scripts/check.sh` checks these. They are the main app's R1 to R12.

| # | Rule |
|---|---|
| R1 | Only `lib/data/services/audio/` imports the audio packages |
| R2 | Only `lib/data/services/` imports plugin packages |
| R3 | `lib/ui/` never imports services |
| R4 | Views never import `lib/data/` |
| R5 | ViewModels never import Flutter UI or `provider` |
| R6 | `lib/data/` and `lib/domain/` never import `lib/ui/` |
| R7 | `lib/domain/` is plain Dart (and `foundation.dart`) |
| R8 | A feature never imports another feature |
| R9 | A repository never imports another repository |
| R10 | No URLs outside `lib/config/` |
| R11 | No hard-coded `Text('…')`; text goes in `lib/l10n/app_en.arb` |
| R12 | No `Navigator.push` in screens |

## The core, and the screens

Everything outside `lib/ui/` and `lib/routing/` is the core and has no screens
in it. The pages in `lib/ui/programs/` are only there to try it: the main app
can draw its own over the same repositories and ViewModels.

| Function | Start from | Needs |
|---|---|---|
| R2 address | `config/media_config.dart` | Nothing; no keys |
| List of programs, saved for offline | `EpisodeRepository` | `http`, `path_provider` |
| By day and time, topic, year | `EpisodeCatalog.airingOn`, `byTopic`; `ProgramRecordings.inYear` | Nothing |
| Search | `CatalogSearch`, `SearchViewModel` | Nothing |
| Play, speed, continue | `EpisodePlayerRepository` | Step 3 below |
| Downloads | `EpisodeDownloadRepository` | `background_downloader` |
| Follow, like, recent searches | `LibraryRepository` | `shared_preferences` |
| Share | `EpisodeShareRepository` | The main app's own `ShareService` |
| Video | `EpisodeVideoRepository` | `video_player` |

`dependencies.dart` shows how each is made. The sleep timer and Back to live
aren't here, because the main app already has them.

## Moving a feature to the main app

Tried on 2026-12-28 on a copy of the main app (version 3.0.0+9): the core and
the ViewModels copied in with no clash of names, passed `flutter analyze` after
the packages, texts and styles were added, and their own tests passed there.
The screens and the audio handler weren't connected. `share_service.dart`,
its fake and `app_log.dart` are the main app's own files: don't copy them.

1. Copy the models, services, repositories, `ui/programs/`, tests and fakes.
   Imports don't change: both packages are named `radiomadhuban`. Add
   `background_downloader`, `http` and `video_player` to `pubspec.yaml`.
2. Merge by hand: `main.dart`, `dependencies.dart`, `routes.dart`,
   `router.dart`, `app_en.arb`, and the colours and styles this app adds to
   `app_theme.dart`.
3. Audio: the main app must keep its one handler, `RadioAudioHandler`. Make it
   implement `EpisodeAudioService` too, with an `EpisodeController` beside its
   `LiveRadioController`. Starting a recording stops live radio, and Play on
   Live stops the recording (OND-08, OND-09). Never add a second handler.
   Add the back and forward icons to `res/raw/keep.xml`.
4. Screens: the Programs tab shows `ProgramsScreen`; My library and Downloads
   open on top of it. Here they are plain light pages. There, put them in
   `SkyPage` and take colours from `SkyLook`, because its pages are dark at
   night. The now-playing strip also has to show recordings (OND-10).
5. Paths: Programs is `/programs` there and `/` here. Search is `/search` in
   both, so join them there. Don't name anything `follow`: the main app's
   `/follow` is "Follow us" (social media).
6. Downloads: start `EpisodeDownloadController` in `main.dart`, and keep the
   `episodes` and `episode_details` folders out of Android's backup (here
   `allowBackup` is off).
7. Video: screens get the picture as a `VideoSurface` from `dependencies.dart`,
   because they may not import services.
8. Papers: D44 and OND-01, OND-02 and OND-15 say Archive.org and YouTube, and
   favourites (OD-16) are marked Later. Change them before the work starts.
   D59 (the tabs) changes only if Podcasts gets a tab of its own.
9. Before the App Store: the download plugin contains photo-library code this
   app never uses. Build with its `BYPASS_PERMISSION_IOS…` settings, or Apple
   asks for a photo-library text in `Info.plist` (see the plugin's
   `doc/permissions.md`).
