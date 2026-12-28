# Radio Madhuban R2 demo

A prototype Flutter app that lists, plays and downloads Radio Madhuban
programmes from Cloudflare R2. What works here moves into the main Radio
Madhuban app later, so the structure, rules and package versions are the same.

| Step | State |
|---|---|
| Programs with picture and RJ, and a page for each | Built |
| Play, with seek and lock-screen controls | Built |
| Download, cancel, delete, play offline | Built |
| Downloads screen, with space used, a storage limit and a Wi-Fi only setting | Built |
| Continue an audio recording where the listener stopped | Built |
| Offer to delete a downloaded recording once it is finished | Built |
| Video recordings | Built |
| Follow programs and albums, like recordings, see both in My library | Built |
| Search in English and Hindi, on the phone | Built |
| Playback speed, and sharing a recording's link | Built |
| Programs by day and time, by topic, and recordings by year (functions only, no screen) | Built |
| Albums, shown as folders in their own tab | Built |

## Run it

Needs Flutter 3.50.3 (`.fvmrc`).

```bash
flutter pub get
flutter run                                                        # the demo bucket
flutter run --dart-define=R2_BASE_URL=https://pub-xxxx.r2.dev      # another bucket
flutter run --dart-define=R2_BASE_URL=                             # built-in sample list
./scripts/check.sh                                                 # run before every commit
```

The demo bucket's address is in `lib/config/media_config.dart`, so an editor's
Run button works too. It is public. **Never put R2 access keys in this repository or the
app.** On an iPhone, choose your team in Xcode first (Runner, Signing).

## The bucket

A public R2 bucket can't list its own files, so `catalog.json` at the top of
the bucket names them. The upload page writes it:

```json
{
  "version": 1,
  "programs": [
    { "id": "jpmak", "name": "JPMAK", "group": "Weekdays", "rj": "RJ name", "broadcastTime": "09:00",
      "artwork": "programs/jpmak/cover-1a2b3c4d.jpg" }
  ],
  "episodes": [
    { "id": "jpmak-2019-03-16", "programId": "jpmak", "title": "Introduction",
      "kind": "audio", "broadcastAt": "2019-03-16T09:00",
      "file": "programs/jpmak/audio/2019-03-16-introduction-1a2b3c4d.mp3" }
  ]
}
```

**Programs** need `id` and `name`. Optional: `group` (the heading on the
home screen, such as `Weekdays`), `rj`, `broadcastTime` (India time),
`artwork`, `description`, and four for search and lists: `nameHindi`, `topic`
(such as `Health`), `days` on air (`[1, 3]`; Monday is 1, Sunday 7) and `since`
(the year it began). Without `days`, the group `Weekdays` means Monday to Friday
and `Weekends` Saturday and Sunday. The app shows programs in this order.

**Episodes** need `id`, `title` and `file`. Optional: `programId`, `kind`
(`audio` or `video`), `broadcastAt` (India time, or only the date),
`number` (the episode's number), `guest`, `description`, `artwork` (its own
thumbnail), `durationSeconds`, `sizeBytes`, and `downloadable` (`false` if the station
hasn't cleared it for download). Without `rj` or `artwork`, the program's
are used. The app shows the newest first, then the higher number.

**Albums** (optional list `albums`) need `id` and `name`, and can have
`artwork`, `description`, `rj` (its host), `nameHindi`, `topic`, `days` and
`since`. A file is in an album when its episode has the
album's `albumId`; it then needs no `programId`. Files show by `number`, lowest
first, then in the order of the list.

An older entry with no `programId` or `albumId` goes under the program named in its
`programme` field, or else under "Other recordings".

Videos should be MP4 with H.264 video and AAC sound, which every phone plays.

- Never change an `id` once it is published.
- Paths start at the top of the bucket, with no leading `/`.
- An entry with a mistake is left out; the others still show.
- Give a replaced recording or picture a new file name, or listeners may get a cached copy.

## Downloads

- Files stay in the app's own storage: other apps can't see them, they need no
  storage permission, and uninstalling the app removes them.
- The Downloads screen (the button at the top of the first screen) lists every
  recording on the phone with its size, and the total space used (OND-19).
- Each recording's details and picture are saved with it, so it can be played
  and deleted offline, and after the station takes it out of `catalog.json`.
- Downloads use Wi-Fi only until the listener turns that off on the Downloads
  screen (OND-20). On mobile data the row says so and offers "Use mobile data"
  for that one recording. Turning the setting on again leaves downloads that
  have already started as they are.
- The storage limit (500 MB, 1 GB or 2 GB; 1 GB at first) is chosen on the
  Downloads screen. A download that doesn't fit isn't started, and the app
  says so. Nothing is ever deleted by itself, also when the limit is lowered.
  The check uses `sizeBytes`; without it, a recording can go over the limit.
- When a downloaded audio recording has played to the end, the player offers to
  delete it. Not for one the station no longer lists, as it can't come back.
- With both audio and video downloaded, All, Audio and Video choose what shows.
- They carry on in the background and are left out of phone backups.
- A downloaded copy doesn't change when the station replaces the file in R2.
  Delete it and download again to get the new one.

## My library

The heart at the top of the first screen opens it: recordings started and not
finished, liked ones, then the followed programs and albums with all their
recordings, newest first. It is saved on the phone only, by `id`: no account,
and nothing is sent. So never change an `id`.

## Search

It searches the list already on the phone, so it works offline and nothing
typed is sent. It looks in titles, programs, guests, RJs, topics, descriptions,
dates and days on air. English and Hindi letters find the same names, and a small
list of words with the same meaning (`water`, `paani`, `पानी`) is in
`lib/domain/search/search_words.dart`. Close spellings show only when nothing
matches exactly.

## Share

Sends the title, the program and the recording's public address in the bucket.
The address changes if the file is moved, and old shared links then stop working.

## Continue where you stopped

The place in each audio recording is saved on the phone every 10 seconds, and
when it is paused, moved or changed (OND-12). A finished one starts from the
beginning. The last 500 recordings are remembered. Videos start from the
beginning.

See [ARCHITECTURE.md](ARCHITECTURE.md) for how the code is organised.
