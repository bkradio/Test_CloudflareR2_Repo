// Sorts the files that are already in the bucket: which are albums, and which
// should move to their program's folder. This only reads their names.

const PLAYABLE = /\.(mp3|m4a|aac|wav|mp4|m4v|mov)$/i;
const NOT_PLAYABLE = /\.(wma|wmv|ogg|oga|opus|flac|amr|aiff?|avi|mkv|webm|3gp|mpe?g|flv|ra|rm|mid)$/i;
const PICTURE = /\.(jpe?g|png|webp)$/i;
const byName = new Intl.Collator('en', { numeric: true, sensitivity: 'base' }).compare;

const folderOf = (key) => key.slice(0, Math.max(0, key.lastIndexOf('/')));
const nameOf = (path) => path.slice(path.lastIndexOf('/') + 1);

// Tags and folders are typed by hand: "yuva-manch" is still Yuva Manch.
export const sameProgram = (a, b) => [a, b].map((name) => (name ?? '').normalize('NFC').toLowerCase().replace(/[\s\-_.]+/g, ''))
  .every((name, _, [first]) => name && name === first);

// Where this page put files before each program had its own folder in Audio.
const OLD_LAYOUT = /^programs\/[a-z0-9-]+\/(audio|video|thumbnails)\//;
const OLD_PICTURES = /^(programs|thumbnails|artwork)\//;

/** True for a file that is for a program, not an album. */
function isShowFile(key, shows) {
  const [top, folder, ...rest] = key.split('/');
  if (OLD_LAYOUT.test(key) || top === 'Thumbnails') return true;
  if (!['Audio', 'Video'].includes(top)) return false;
  return !rest.length || shows.some((show) => sameProgram(show, folder));
}

/**
 * The folders with files that the catalog doesn't have yet, as
 * { folder, name, artwork, album, files: [{ key, size, title, number }] },
 * and the names of files that phones can't play or that are in no folder.
 * `shows` are the new files that belong to programs, which Organize handles.
 * `ignored` are paths to pass over, such as old copies.
 */
export function findAlbums(objects, { episodes, albums, folders: programFolders = {} }, ignored = new Set()) {
  const programs = Object.values(programFolders);
  const known = new Set(episodes.map((episode) => episode?.file));
  const folders = new Map();
  const pictures = new Map();
  const unplayable = [];
  const loose = [];
  const shows = [];
  for (const { key, size } of objects) {
    const folder = folderOf(key);
    if (nameOf(key).startsWith('.') || ignored.has(key)) continue;
    if (isShowFile(key, programs)) {
      if (PLAYABLE.test(key) && size > 0 && !known.has(key)) shows.push(key);
    } else if (PICTURE.test(key)) pictures.set(folder, [...(pictures.get(folder) ?? []), key]);
    else if (NOT_PLAYABLE.test(key)) unplayable.push(key);
    else if (PLAYABLE.test(key) && size > 0) {
      if (!folder) {
        if (!known.has(key)) loose.push(key);
      } else folders.set(folder, [...(folders.get(folder) ?? []), { key, size }]);
    }
  }
  const names = albumNames([...folders.keys()]);
  const found = [];
  for (const [folder, all] of folders) {
    const files = withTitles(all).filter(({ key }) => !known.has(key));
    if (!files.length) continue;
    const album = albums.find((item) => item?.folder === folder);
    found.push({ folder, name: album?.name ?? names.get(folder), artwork: bestPicture(pictures.get(folder)), album, files });
  }
  return { found: found.sort((a, b) => byName(a.name, b.name)), unplayable, loose, shows };
}

/**
 * Albums/Songs is "Songs", and Albums/Songs/Part 2 is "Songs / Part 2": the
 * part of the path that a top folder's albums share is left out.
 */
function albumNames(folders) {
  const names = new Map();
  for (const folder of folders) {
    const parts = folder.split('/');
    if (parts.length === 1) {
      names.set(folder, folder);
      continue;
    }
    const parents = folders.map((other) => other.split('/'))
      .filter((other) => other[0] === parts[0] && other.length > 1).map((other) => other.slice(0, -1));
    let shared = 0;
    while (parents.every((parent) => shared < parent.length && parent[shared] === parents[0][shared])) shared++;
    names.set(folder, parts.slice(shared).join(' / '));
  }
  return names;
}

const LEADING_NUMBER = /^(\d{1,3})(?:\s*[-.)]\s*|\s+)(?=\D)/;

/**
 * The file name is the title. A number in front is the track number, but only
 * where most files in the folder have one: "100 Names" alone is a title.
 */
function withTitles(files) {
  const named = files.map((file) => ({
    ...file, title: nameOf(file.key).replace(/\.[^.]+$/, '').replace(/_/g, ' ').replace(/\s+/g, ' ').trim(),
  })).sort((a, b) => byName(a.title, b.title));
  const numbered = named.filter(({ title }) => Number(title.match(LEADING_NUMBER)?.[1]) > 0).length;
  return named.map(({ key, size, title }) => {
    const found = numbered > 1 && numbered * 2 > named.length ? title.match(LEADING_NUMBER) : null;
    const number = Number(found?.[1]);
    return number > 0
      ? { key, size, title: title.slice(found[0].length).slice(0, 200), number }
      : { key, size, title: title.slice(0, 200) || nameOf(key).slice(0, 200) };
  });
}

function bestPicture(keys = []) {
  return keys.find((key) => /^(cover|folder|album|front|thumb)/i.test(nameOf(key))) ?? keys[0];
}

// ---------- Organizing: Audio/<program>/<year>/, Video/<program>/<year>/ and
// Thumbnails/<program>/

/** Short, and the same as the server's: a copy keeps it to name its original. */
async function idFor(path) {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(path));
  return Array.from(new Uint8Array(hash).subarray(0, 6), (byte) => byte.toString(16).padStart(2, '0')).join('');
}

/** The file's own name. The random ending that this page used to add goes. */
const plainName = (key) => nameOf(OLD_LAYOUT.test(key) ? key.replace(/-[0-9a-f]{8}(?=\.[^.]+$)/, '') : key).normalize('NFC');

const mediaFolder = (key) => (/\.(mp4|m4v|mov)$/i.test(key) ? 'Video' : 'Audio');

/** Without a date nobody knows the year, so a file in a year's folder stays there. */
function recordingFolder(key, programFolder, date) {
  const folder = `${mediaFolder(key)}/${programFolder}`;
  const year = String(date ?? '').match(/^\d{4}(?=-)/)?.[0];
  if (year) return `${folder}/${year}`;
  const now = folderOf(key);
  return now.startsWith(`${folder}/`) && /^\d{4}$/.test(nameOf(now)) && folderOf(now) === folder ? now : folder;
}

/**
 * What is in the wrong place, compared with the layout above:
 * - moves: files the app uses, as { from, folder, name, size }
 * - strays: playable files that the app doesn't have, as { key, size, folder,
 *   programId, removed }; programId is set if the folder is named after a
 *   program, and removed if this page once added the file
 * - oldCopies: { from, to, size }, where the app now uses the copy
 * - missing: files the app names that are not in the bucket
 * - used: every path that the app names
 */
export async function findPlan(objects, { episodes, programs, albums, folders }) {
  const byKey = new Map(objects.map((object) => [object.key, object]));
  const used = new Set([...episodes, ...programs, ...albums].flatMap((item) => [item?.file, item?.artwork]).filter(Boolean));
  const moves = new Map();
  const missing = [];
  const move = (key, folder) => {
    if (!key || moves.has(key)) return;
    const object = byKey.get(key);
    if (!object) missing.push(key);
    else if (folderOf(key) !== folder) moves.set(key, { from: key, folder, name: plainName(key), size: object.size });
  };
  const movePicture = (key, folder) => {
    if (OLD_PICTURES.test(key ?? '') || key?.startsWith('Thumbnails/')) move(key, `Thumbnails/${folder}`);
  };
  for (const program of programs) if (folders[program?.id]) movePicture(program.artwork, folders[program.id]);
  for (const album of albums) movePicture(album?.artwork, 'Albums');
  for (const episode of episodes) {
    if (episode?.albumId) movePicture(episode.artwork, 'Albums');
    else if (folders[episode?.programId]) {
      move(episode.file, recordingFolder(episode.file ?? '', folders[episode.programId], episode.broadcastAt ?? episode.date));
      movePicture(episode.artwork, folders[episode.programId]);
    }
  }

  // Each copy names the content and the places it came from.
  const copies = new Map();
  for (const object of objects) if (object.copyOf) copies.set(object.copyOf, [...(copies.get(object.copyOf) ?? []), object]);
  const oldCopies = [];
  const strays = [];
  const waiting = new Set(); // copied, but the app was not told yet
  for (const object of objects) {
    const { key, size, etag } = object;
    if (used.has(key)) continue;
    const same = (copies.get(etag) ?? []).filter((copy) => copy.size === size && copy.key !== key);
    const id = same.length ? await idFor(key) : '';
    const from = same.filter(({ copiedFrom }) => copiedFrom?.split(',').includes(id));
    const now = from.find((copy) => used.has(copy.key));
    if (now) oldCopies.push({ from: key, to: now.key, size });
  }
  const old = new Set(oldCopies.map(({ from }) => from));
  const originals = new Map(await Promise.all(objects.filter(({ key }) => !old.has(key) && copies.has(byKey.get(key).etag))
    .map(async ({ key, etag }) => [`${etag} ${await idFor(key)}`, key])));
  for (const { key, copyOf, copiedFrom } of objects) {
    if (!used.has(key) && copyOf && originals.has(`${copyOf} ${copiedFrom?.split(',').at(-1)}`)) waiting.add(key);
  }
  for (const { key, size, uploaded, copyOf } of objects) {
    if (used.has(key) || old.has(key) || waiting.has(key) || !(size > 0)) continue;
    if (!PLAYABLE.test(key) || nameOf(key).startsWith('.')) continue;
    const parts = key.split('/');
    const programId = programs.find((program) => parts.slice(0, -1).some((part) => sameProgram(part, program?.name)))?.id;
    strays.push({ key, size, folder: folderOf(key), programId, removed: Boolean(uploaded || copyOf || OLD_LAYOUT.test(key)) });
  }
  strays.sort((a, b) => byName(a.key, b.key));
  return { moves: [...moves.values()], strays, oldCopies, missing, used };
}

/** Where a stray goes in a program's folder. */
export const strayMove = ({ key, size }, programFolder, date) =>
  ({ from: key, folder: recordingFolder(key, programFolder, date), name: plainName(key), size });

/**
 * Gives each move its new path. A name that is taken gets a number, unless
 * the file there is a copy of the same one from an earlier try that the app
 * doesn't use yet.
 */
export function placeMoves(objects, moves, used) {
  const byKey = new Map(objects.map((object) => [object.key, object]));
  const taken = new Set(moves.filter(({ from, folder }) => folderOf(from) === folder).map(({ from }) => from));
  return moves.map((move) => {
    if (folderOf(move.from) === move.folder) return { ...move, to: move.from };
    const { etag, size } = byKey.get(move.from);
    const [, base, ending] = move.name.match(/^(.*?)(\.[^.]*)?$/);
    for (let number = 1; ; number++) {
      const to = `${move.folder}/${base}${number === 1 ? '' : ` (${number})`}${ending ?? ''}`;
      const there = byKey.get(to);
      if (taken.has(to) || (there && (used.has(to) || there.copyOf !== etag || there.size !== size))) continue;
      taken.add(to);
      return { ...move, to };
    }
  });
}
