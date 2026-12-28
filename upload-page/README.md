# Radio Madhuban upload page

A private web page where the team adds recordings and their details together.
The files go into the R2 bucket and `catalog.json` is updated, so nobody edits
it by hand. It runs on Cloudflare Workers, separate from the app.

- **Upload**: choose or drop one or many MP3 and MP4 files. Their tags fill in
  a table with one row per file. Fix the rows marked in red, then upload all.
  If one file fails, the others go on and only that one needs a retry.
- **Recordings**: correct the details without uploading again, or remove a
  recording from the app. The tags inside the file don't change, and removing
  leaves the file in the bucket.
- **Programs**: each program's name, group, RJ, broadcast time and thumbnail. Every
  recording of the program gets this RJ and time.
- **Albums**: folders that are already in the bucket. **Scan bucket** finds
  every folder with audio or video that isn't in the app yet and adds the ones
  you tick. No file is moved, renamed or copied. Scan again after putting new
  files in R2. Files of programs are left to **Organize**.
- **Organize**: puts every recording in its program's folder. See below.

## Organizing the bucket

1. **Check the bucket** changes nothing. It shows the old and new path of every
   file, and the files that are not in the app. Choose a program for those that
   should be. The Album tag, the folder or the file name may have chosen one
   already.
2. **Organize** copies each file, checks that the copy is the same, and then
   changes the path in `catalog.json`. Ids and details stay as they are, so
   finished downloads keep playing. If it is cut off, check and organize again.
3. **Delete old copies** is separate. Phones that haven't restarted the app
   still use the old paths, so wait about 30 days, or until every test phone
   has restarted the app and has no download waiting. Only files that have a
   checked copy, which the app uses, can be deleted.

Until the old copies are deleted, the moved files take twice the space. The
folder has the program's name, so after renaming a program, organize again.
Don't move files by hand in R2: the app would no longer find them.

## Tagging the files

Use a tag editor that can add custom fields, such as Mp3tag or Kid3.

| Detail | Tag | If it is missing |
|---|---|---|
| Program | Album, spelled as in the Programs list | read from the file name, or chosen in the table |
| Title | Title | read from the file name |
| Thumbnail | Cover picture | the program's thumbnail |
| Episode number | Track number | left empty |
| Description | Comment | left empty |
| Guest | custom field `GUEST` | left empty |
| Broadcast date | custom field `BROADCAST_AT`, such as `2019-03-16` | read from a name like `16-03-2019 Introduction JPMAK.mp3` |

Each recording needs a broadcast date or an episode number, so the app can put
it in order. Everything can be corrected in the table before uploading.

The program decides the RJ and broadcast time. The Artist tag and a time in
`BROADCAST_AT` are used only when the program has none, or when the page adds a
new program from the tags. The Year or Date tag is ignored, because it is often
the day the file was made.

Large pictures are made smaller, to 1000 pixels at most.

## Try it on this computer

Needs [Node.js](https://nodejs.org) 22.19 or newer (`brew install node`).
This uses a pretend bucket, so nothing reaches Cloudflare.

```bash
cd upload-page
npm install
npm run dev        # then open http://localhost:8787
```

## Put it in your Cloudflare account

1. In `wrangler.jsonc`, set `bucket_name` to your bucket's exact name.
2. Run these. The first opens Cloudflare in the browser to sign in.

   ```bash
   npx wrangler login
   npm run deploy
   ```

   It prints the page's address, ending in `workers.dev`. The page says it is
   locked until step 4 is done.
3. For sign-in by emailed code: Cloudflare dashboard, **Zero Trust**,
   **Integrations**, **Identity providers**, **Add new identity provider**,
   **One-time PIN**.
4. **Workers & Pages**, **radio-madhuban-upload**, **Access** tab, **Protect
   this Worker behind Access**, **All traffic**. The policy decides who gets
   in. Allow an email domain, or, for named people only, use a policy with an
   **Include** rule of type **Emails**. Then **Apply Access**.
5. Open the address and sign in.

To put a changed version online, run `npm run deploy` again.

## Limits (checked 23 December 2026)

| | Free allowance |
|---|---|
| Workers | 100,000 requests a day, 10 ms of processor time each |
| One request | 100 MB, so the page sends files in 10 MB parts |
| R2 | 10 GB stored, 1 million writes and 10 million reads a month |
| Cloudflare Access | 50 people |

The page accepts files up to 5 GB each.

## What it writes

```
catalog.json
Audio/Yuva Manch/2026/Introduction.mp3
Audio/Yuva Manch/Without a date.mp3
Video/Yuva Manch/2026/New topic.mp4
Thumbnails/Yuva Manch/cover-1a2b3c4d.jpg    (the program's)
Thumbnails/Yuva Manch/…                     (one for each recording that has its own)
Thumbnails/Albums/…                         (chosen here for albums and their files)
```

The year is from the broadcast date. A recording that has only a number goes
directly in its program's folder. If you add or change the date later,
**Organize** offers to move the file.

A file keeps its name. If the name is taken, the new one becomes
`Introduction (2).mp3`, so it never replaces an old one. Files elsewhere keep
working, and **Organize** moves them.

`programs` in `catalog.json`, in the order the app shows them:

| Field | Example |
|---|---|
| `id` | `jpmak`; never changes, even if the name does |
| `name` | text |
| `group` | optional; the heading in the app, such as `Weekdays` |
| `rj`, `broadcastTime`, `artwork`, `description` | optional; the time is `09:00`, in India |

The page starts with the station's nine programs (`STARTER_PROGRAMS` in
`src/details.js`) while no program in the file has a group.

`albums`, by name. Each is one folder in the bucket:

| Field | Example |
|---|---|
| `id` | `album-930277cf5778`, made from the folder's path, so a new scan keeps it |
| `name` | the folder's name, or `Album / Folder` for a folder inside an album |
| `folder` | the folder's path, for this page only |
| `artwork`, `description` | optional; the picture is one from the folder or from a file's tags |

An album's files are `episodes` with an `albumId`. They need no program, date
or number. The title is the file name, and a number in front becomes `number`
where most files in the folder have one.

`episodes`, new uploads first and album files last. Fields the page doesn't know are kept.

| Field | Example |
|---|---|
| `id` | `jpmak-2019-03-16-1a2b3c4d`, never changes |
| `programId` | a program's `id` |
| `title`, `kind`, `file` | `kind` is `audio` or `video`; `file` is the path in the bucket |
| `broadcastAt` | `2019-03-16T09:00`, India time; only the date if no time is known; left out without a date |
| `number` | the episode number, from 1 |
| `guest`, `description` | optional text |
| `rj`, `artwork` | only when they differ from the program's |
| `durationSeconds`, `sizeBytes`, `downloadable` | numbers, and `true` or `false` |
| `album` | optional text |

The first catalog had `programme` (a name) and `date` instead. The first save
adds a program for each name and sets `programId`. Editing a recording turns
its `date` into `broadcastAt`.

The whole list is one file, which every phone downloads. It works well for a
few thousand recordings. Far beyond 5,000, the free plan's processor time can
run out, and the list should be split up.

`catalog.json` is public, like the rest of the bucket, so don't put private
notes in it.

## Code

`src/worker.js` answers requests and `src/details.js` checks the details. The
page is `src/page.html`, `page.css` and `page.client.js`, and
`tags.client.js` reads the tags and `folders.client.js` sorts the bucket's files
into albums and program folders, both in the browser. `npm test` runs the tests.
