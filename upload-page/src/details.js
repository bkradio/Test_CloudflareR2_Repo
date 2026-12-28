// Turns what the page sends into catalog.json entries. No Cloudflare code
// here, so it can be tested on its own.

export class BadRequest extends Error {}

/** Formats that both Android and iOS play. */
export const MEDIA_TYPES = {
  mp3: ['audio', 'audio/mpeg'],
  m4a: ['audio', 'audio/mp4'],
  aac: ['audio', 'audio/aac'],
  wav: ['audio', 'audio/wav'],
  mp4: ['video', 'video/mp4'],
  m4v: ['video', 'video/mp4'],
  mov: ['video', 'video/quicktime'],
};

export const IMAGE_TYPES = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

export function mediaType(fileName) {
  const extension = String(fileName).split('.').pop().toLowerCase();
  const found = Object.hasOwn(MEDIA_TYPES, extension) && MEDIA_TYPES[extension];
  if (!found) {
    throw new BadRequest('Choose an MP3, M4A, AAC, WAV, MP4, M4V or MOV file.');
  }
  return { extension, kind: found[0], contentType: found[1] };
}

// ---------- Where files go: Audio/Yuva Manch/2026/Introduction.mp3
//
// The year is from the broadcast date. A recording without one goes directly
// in its program's folder. Videos go in Video/<program>/<year>/, and pictures
// in Thumbnails/<program>/.

const FOLDERS = { audio: 'Audio', video: 'Video' };

/** A name without the characters that make trouble in addresses and folders. */
export function cleanName(value) {
  const clean = String(value ?? '').normalize('NFC')
    .replace(/[\u0000-\u001f\u007f/\\#?%:*"<>|]/g, ' ').replace(/\s+/g, ' ');
  return Array.from(clean).slice(0, 100).join('').replace(/^[\s.]+|[\s.]+$/g, '');
}

/** Each program's folder, by the program's id. No two share one. */
export function programFolders(programs) {
  const taken = new Set();
  const folders = {};
  for (const program of programs) {
    if (!program?.id) continue;
    const base = cleanName(program.name) || program.id;
    let folder = base;
    for (let number = 2; taken.has(folder.toLowerCase()); number++) folder = `${base} (${number})`;
    taken.add(folder.toLowerCase());
    folders[program.id] = folder;
  }
  return folders;
}

/** The folder and name for a new file. The file keeps the name it had. */
export function mediaPlace(fileName, programFolder, date) {
  const { extension, kind } = mediaType(fileName);
  const name = cleanName(fileName.slice(0, -extension.length - 1)) || 'recording';
  const year = broadcastAt(date)?.slice(0, 4);
  return { start: [FOLDERS[kind], programFolder, year, name].filter(Boolean).join('/'), end: `.${extension}` };
}

/** True for a recording's place in the layout above. */
export function isMediaKey(key) {
  if (typeof key !== 'string' || !/^(Audio|Video)\/[^/\u0000-\u001f]+\/(\d{4}\/)?[^/\u0000-\u001f]+$/.test(key)) return false;
  const extension = key.split('.').pop().toLowerCase();
  return Object.hasOwn(MEDIA_TYPES, extension) && key.startsWith(`${FOLDERS[MEDIA_TYPES[extension][0]]}/`);
}

export const isPictureKey = (key) =>
  typeof key === 'string' && /^Thumbnails\/[^/\u0000-\u001f]+\/[^/\u0000-\u001f]+\.(jpe?g|png|webp)$/i.test(key);

/** `catalog` with every old path replaced. Nothing else changes, ids included. */
export function withNewPaths(catalog, paths) {
  const move = (item) => {
    const changed = ['file', 'artwork'].filter((field) => paths.has(item?.[field]));
    return changed.length
      ? { ...item, ...Object.fromEntries(changed.map((field) => [field, paths.get(item[field])])) } : item;
  };
  return {
    ...catalog, episodes: catalog.episodes.map(move), programs: catalog.programs.map(move), albums: catalog.albums.map(move),
  };
}

/** Every path that the app may ask for. */
export const usedPaths = ({ episodes, programs, albums }) =>
  new Set([...episodes, ...programs, ...albums].flatMap((item) => [item?.file, item?.artwork]).filter(Boolean));

/** Plain letters for ids and addresses. Empty for a name in Hindi. */
function slug(value) {
  return String(value ?? '')
    .normalize('NFKD')
    .toLowerCase()
    .replace(/[\u0300-\u036f'’]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .slice(0, 50)
    .replace(/^-|-$/g, '');
}

function text(value, label, max) {
  if (value == null) return undefined;
  if (typeof value !== 'string') throw new BadRequest(`${label} must be text.`);
  const trimmed = value.trim();
  if (trimmed.length > max) {
    throw new BadRequest(`${label} is too long (${max} characters at most).`);
  }
  return trimmed || undefined;
}

/** Undefined without a date: the app shows the program's usual time anyway. */
export function broadcastAt(date, time) {
  if (!date) return undefined;
  if (typeof date !== 'string' || !isRealDate(date)) {
    throw new BadRequest('The broadcast date is not valid.');
  }
  if (!time) return date;
  if (!isTime(time)) throw new BadRequest('The broadcast time is not valid.');
  return `${date}T${time}`;
}

function isRealDate(value) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const parsed = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(parsed.getTime()) && parsed.toISOString().startsWith(value);
}

const isTime = (value) =>
  typeof value === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(value);

/**
 * `entry` with the details from the form put in. Fields the form doesn't
 * know are kept, and an emptied field is removed. The RJ is left out when it
 * is the program's own, so a program's new RJ reaches those recordings.
 */
export function withDetails(entry, form, programs) {
  const title = text(form.title, 'Title', 200);
  if (!title) throw new BadRequest('Enter a title.');
  // A file in an album can do without a program.
  const inAlbum = Boolean(entry.albumId);
  const program = inAlbum && !form.programId ? undefined : findProgram(programs, form.programId);
  if (form.artwork != null && !isPictureKey(form.artwork) && form.artwork !== entry.artwork) {
    throw new BadRequest('The picture address is not valid.');
  }
  const rj = text(form.rj, 'RJ name', 200);
  const number = episodeNumber(form.number);
  return withoutEmpty({
    ...entry,
    programId: program?.id,
    title,
    number,
    guest: text(form.guest, 'Guest', 200),
    rj: rj === program?.rj ? undefined : rj,
    broadcastAt: broadcastAt(form.date, form.time),
    description: text(form.description, 'Description', 2000),
    album: text(form.album, 'Album', 100),
    artwork: form.artwork ?? undefined,
    downloadable: form.downloadable !== false,
    // Replaced by broadcastAt and programId.
    date: undefined,
    programme: undefined,
  });
}

function episodeNumber(value) {
  if (value == null || value === '') return undefined;
  const number = Number(value);
  if (!Number.isInteger(number) || number < 1 || number > 99999) {
    throw new BadRequest('The episode number must be a whole number, such as 12.');
  }
  return number;
}

function withoutEmpty(entry) {
  return Object.fromEntries(Object.entries(entry).filter(([, value]) => value !== undefined));
}

/** `found` is for a file that was already in the bucket: it may have no date or number. */
export function newEntry({ file, sizeBytes, durationSeconds, form, programs, random, found }) {
  if (!found && !form.date && !form.number) throw new BadRequest('Enter a broadcast date or an episode number.');
  const { kind } = mediaType(file);
  const seconds = Number(durationSeconds);
  return withDetails({
    id: [form.programId, form.date || form.number, random].filter(Boolean).join('-'),
    programId: '',
    title: '',
    kind,
    file,
    sizeBytes,
    durationSeconds: Number.isFinite(seconds) && seconds >= 1 ? Math.round(seconds) : undefined,
  }, form, programs);
}

// ---------- Programs

const sameName = (a, b) => a.trim().toLowerCase() === b.trim().toLowerCase();

export function findProgram(programs, id) {
  const program = programs.find((item) => item?.id === id);
  if (!program) throw new BadRequest('Choose a program.');
  return program;
}

/** A program's id never changes, even if its name does. */
function newProgramId(name, programs) {
  const base = slug(name) || 'program';
  const taken = new Set(programs.map((item) => item?.id));
  for (let number = 1; ; number++) {
    const id = number === 1 && slug(name) ? base : `${base}-${number}`;
    if (!taken.has(id)) return id;
  }
}

export function withProgramDetails(program, form, programs) {
  const name = text(form.name, 'Program name', 100);
  if (!name) throw new BadRequest('Enter the program name.');
  if (programs.some((item) => item?.id !== program.id && sameName(String(item?.name ?? ''), name))) {
    throw new BadRequest(`There is already a program called “${name}”.`);
  }
  if (form.broadcastTime && !isTime(form.broadcastTime)) {
    throw new BadRequest('The broadcast time is not valid.');
  }
  return withoutEmpty({
    ...program,
    name,
    rj: text(form.rj, 'RJ name', 200),
    broadcastTime: form.broadcastTime || undefined,
    group: text(form.group, 'Group', 50),
    description: text(form.description, 'Description', 2000),
  });
}

export function newProgram(form, programs) {
  const program = withProgramDetails({ id: '' }, form, programs);
  return { ...program, id: newProgramId(program.name, programs) };
}

/** The station's programs, for a catalog that has no groups yet. */
const STARTER_PROGRAMS = [
  ['Weekdays', ['Suprabhat', 'Yuva Manch', 'Sahaj Swasthya', 'Sapno Ki Sair']],
  ['Weekends', ['Hamrahi', 'Career Options', 'Nayi Duniya']],
  ['Series', ['Adhyatmikata Se Sampurnata Ki Aur', 'Ek Geet Ek Naara']],
].flatMap(([group, names]) => names.map((name) => ({ id: slug(name), name, group })));

/** The starter programs first, then any others the catalog already has. */
function withStarters(programs) {
  if (programs.some((program) => program?.group)) return [...programs];
  const isStarter = (program) => STARTER_PROGRAMS.some(({ id }) => id === program?.id);
  return [
    ...STARTER_PROGRAMS.map((starter) => ({ ...starter, ...programs.find((program) => program?.id === starter.id) })),
    ...programs.filter((program) => !isStarter(program)),
  ];
}

/**
 * Checks the file, and puts recordings that only have a program's name (the
 * first catalog) under a program with an id.
 */
export function readCatalog(json) {
  if (json?.version !== 1 || !Array.isArray(json.episodes)
      || (json.programs !== undefined && !Array.isArray(json.programs))
      || (json.albums !== undefined && !Array.isArray(json.albums))) {
    throw new Error('catalog.json is not a version 1 catalog');
  }
  const programs = withStarters(json.programs ?? []);
  const episodes = json.episodes.map((episode) => {
    if (typeof episode?.programme !== 'string' || !episode.programme.trim() || episode.programId) return episode;
    const { programme, ...rest } = episode;
    let program = programs.find((item) => sameName(String(item?.name ?? ''), programme));
    if (!program) {
      program = { id: newProgramId(programme, programs), name: programme.trim() };
      programs.push(program);
    }
    return { ...rest, programId: program.id };
  });
  return { ...json, programs, albums: json.albums ?? [], episodes };
}

// ---------- Albums: folders that were already in the bucket

/** Short, and always the same for the same path, so a new scan changes no id. */
export async function idFor(path) {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(path));
  return Array.from(new Uint8Array(hash).subarray(0, 6), (byte) => byte.toString(16).padStart(2, '0')).join('');
}

/** Checks what the scan found, and gives each folder and file its id. */
export async function readFoundAlbums(found) {
  if (!Array.isArray(found) || !found.length) throw new BadRequest('Choose at least one album.');
  return Promise.all(found.map(async ({ folder, name, artwork, files }) => {
    if (typeof folder !== 'string' || !folder || !Array.isArray(files)) {
      throw new BadRequest('The album is not valid.');
    }
    const inFolder = (key) => typeof key === 'string' && key.startsWith(`${folder}/`);
    if (artwork != null && !(inFolder(artwork) && /\.(jpe?g|png|webp)$/i.test(artwork))) {
      throw new BadRequest('The album picture is not valid.');
    }
    const albumId = `album-${await idFor(folder)}`;
    return {
      album: withoutEmpty({ id: albumId, ...albumDetails({ name }), artwork: artwork ?? undefined, folder }),
      entries: await Promise.all(files.map(async ({ key, size, title, number }) => {
        if (!inFolder(key)) throw new BadRequest('A file is not in its album folder.');
        return withoutEmpty({
          id: `file-${await idFor(key)}`,
          albumId,
          title: text(title, 'Title', 200) ?? key.slice(folder.length + 1),
          kind: mediaType(key).kind,
          file: key,
          sizeBytes: size > 0 ? size : undefined,
          number: episodeNumber(number),
        });
      })),
    };
  }));
}

/** Adds only what the catalog doesn't have yet. */
export function addAlbums(catalog, found) {
  const files = new Set(catalog.episodes.map((episode) => episode?.file));
  const albums = [...catalog.albums];
  const added = [];
  for (const { album, entries } of found) {
    let id = albums.find((item) => item?.folder === album.folder)?.id;
    if (!id) {
      id = album.id;
      albums.push(album);
    }
    for (const entry of entries) {
      if (!files.has(entry.file)) added.push({ ...entry, albumId: id });
      files.add(entry.file);
    }
  }
  return { ...catalog, albums: sortAlbums(albums), episodes: [...catalog.episodes, ...added] };
}

export function findAlbum(albums, id) {
  const album = albums.find((item) => item?.id === id);
  if (!album) throw new BadRequest('This album is no longer in the list. Reload the page.');
  return album;
}

export function albumDetails(form) {
  const name = text(form.name, 'Album name', 200);
  if (!name) throw new BadRequest('Enter the album name.');
  return { name, description: text(form.description, 'Description', 2000) };
}

export function withAlbumDetails(album, form) {
  return withoutEmpty({ ...album, ...albumDetails(form) });
}

export function sortAlbums(albums) {
  return albums.toSorted((a, b) => String(a?.name).localeCompare(String(b?.name), 'en', { numeric: true }));
}
