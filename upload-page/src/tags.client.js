// Reads the tags inside an MP3, AAC, MP4, M4A or MOV file, in the browser.
// Only the tag part of the file is read, so a large video is quick too.
//
//   program  album            TALB   ©alb
//   rj       artist           TPE1   ©ART
//   title    title            TIT2   ©nam
//   picture  cover            APIC   covr
//   number   track            TRCK   trkn
//   description  comment      COMM   ©cmt, desc
//   when     BROADCAST_AT     TXXX   ----     2019-03-16T09:00
//   guest    GUEST            TXXX   ----

const MAX_TAG_BYTES = 30 * 1024 * 1024;

/** The tags found; {} if there are none or they are damaged. */
export async function readTags(file) {
  try {
    const head = await bytes(file, 0, 12);
    if (text(head, 0, 3) === 'ID3') return tidy(await readId3(file, head));
    if (text(head, 4, 8) === 'ftyp') return tidy(await readMp4(file));
  } catch (error) {
    console.warn('Could not read the tags', error);
  }
  return {};
}

function tidy(found) {
  const tags = {};
  for (const key of ['program', 'rj', 'title', 'guest']) {
    const value = found[key]?.replace(/\s+/g, ' ').trim();
    if (value) tags[key] = value;
  }
  const description = found.description?.replace(/\r\n?/g, '\n').trim();
  if (description) tags.description = description;
  // A track can also be "5/20", the fifth of twenty.
  const number = parseInt(found.number, 10);
  if (number > 0) tags.number = number;
  const when = readWhen(found.when);
  if (when) Object.assign(tags, when);
  const type = found.picture && pictureType(found.picture);
  if (type) tags.picture = new Blob([found.picture], { type });
  return tags;
}

/** Reads 2019-03-16T09:00, 2019-03-16 09:00, 16-03-2019 9:00 or only a date. */
export function readWhen(value) {
  const found = String(value ?? '').trim()
    .match(/^(?:(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})|(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}))(?:[T ]+(\d{1,2}):(\d{2})(?::\d{2})?)?$/);
  if (!found) return null;
  const [, y1, m1, d1, d2, m2, y2, hour, minute] = found;
  const date = realDate(y1 ?? y2, m1 ?? m2, d1 ?? d2);
  if (!date) return null;
  if (hour === undefined) return { date };
  if (Number(hour) > 23 || Number(minute) > 59) return { date };
  return { date, time: `${hour.padStart(2, '0')}:${minute}` };
}

/** YYYY-MM-DD, or '' if there is no such day. */
export function realDate(year, month, day) {
  const date = `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
  const parsed = new Date(`${date}T00:00:00Z`);
  return !Number.isNaN(parsed.getTime()) && parsed.toISOString().startsWith(date) ? date : '';
}

function pictureType(data) {
  if (data[0] === 0xff && data[1] === 0xd8) return 'image/jpeg';
  if (data[0] === 0x89 && text(data, 1, 4) === 'PNG') return 'image/png';
  if (text(data, 0, 4) === 'RIFF' && text(data, 8, 12) === 'WEBP') return 'image/webp';
  return null;
}

const bytes = async (file, start, end) => new Uint8Array(await file.slice(start, end).arrayBuffer());
const text = (data, start, end) => String.fromCharCode(...data.subarray(start, end));
const number = (data, at) => ((data[at] << 24) | (data[at + 1] << 16) | (data[at + 2] << 8) | data[at + 3]) >>> 0;
// ID3 sizes keep the top bit of each byte empty.
const safeNumber = (data, at) => (data[at] << 21) | (data[at + 1] << 14) | (data[at + 2] << 7) | data[at + 3];

// ---------- ID3v2 (MP3, AAC)

async function readId3(file, head) {
  const version = head[3];
  const flags = head[5];
  const size = safeNumber(head, 6);
  if (version < 2 || version > 4 || size > MAX_TAG_BYTES) return {};
  let data = await bytes(file, 10, 10 + size);
  // Before 2.4, "unsynchronisation" covers the whole tag.
  if (flags & 0x80 && version < 4) data = unsync(data);
  let at = 0;
  if (flags & 0x40 && version === 3) at = 4 + number(data, 0);
  if (flags & 0x40 && version === 4) at = safeNumber(data, 0);

  const short = version === 2;
  const headerSize = short ? 6 : 10;
  const found = {};
  while (at + headerSize <= data.length && data[at] !== 0) {
    const id = text(data, at, at + (short ? 3 : 4));
    const length = short
      ? (data[at + 3] << 16) | (data[at + 4] << 8) | data[at + 5]
      : version === 3 ? number(data, at + 4) : frameLength(data, at);
    const format = short ? 0 : data[at + 9];
    const start = at + headerSize;
    at = start + length;
    if (!/^[A-Z0-9]+$/.test(id) || at > data.length) break;
    let frame = data.subarray(start, at);
    if (version === 3 && format & 0xc0) continue; // compressed or encrypted
    if (version === 4) {
      if (format & 0x0c) continue;
      if (format & 0x40) frame = frame.subarray(1); // group id
      if (format & 0x01) frame = frame.subarray(4); // original length
      if (format & 0x02 || flags & 0x80) frame = unsync(frame);
    }
    if (id === 'TALB' || id === 'TAL') found.program ??= id3Text(frame);
    if (id === 'TPE1' || id === 'TP1') found.rj ??= id3Text(frame);
    if (id === 'TIT2' || id === 'TT2') found.title ??= id3Text(frame);
    if (id === 'TXXX' || id === 'TXX') {
      const [name, value] = id3Strings(frame);
      const field = customField(name);
      if (field) found[field] ??= value;
    }
    if (id === 'TRCK' || id === 'TRK') found.number ??= id3Text(frame);
    if (id === 'COMM' || id === 'COM') {
      const [name, value] = id3Strings(frame, 4);
      // Comments with a name are notes that programs such as iTunes leave.
      if (!name.trim()) found.description ??= value;
    }
    if (id === 'APIC' || id === 'PIC') found.picture ??= id3Picture(frame, short);
  }
  return found;
}

/** 2.4 sizes are "safe" numbers, but some programs write ordinary ones. */
function frameLength(data, at) {
  const safe = safeNumber(data, at + 4);
  const plain = number(data, at + 4);
  if (safe === plain) return safe;
  if (plain & 0x80808080) return plain;
  const fits = (length) => {
    const next = at + 10 + length;
    return next === data.length || (next < data.length && (data[next] === 0 || /^[A-Z0-9]{4}$/.test(text(data, next, next + 4))));
  };
  return !fits(safe) && fits(plain) ? plain : safe;
}

function unsync(data) {
  const out = new Uint8Array(data.length);
  let length = 0;
  for (let i = 0; i < data.length; i++) {
    out[length++] = data[i];
    if (data[i] === 0xff && data[i + 1] === 0) i++;
  }
  return out.subarray(0, length);
}

function customField(name) {
  const plain = (name ?? '').trim().toLowerCase().replace(/[_ ]/g, '');
  return { broadcastat: 'when', guest: 'guest', description: 'description', comment: 'description' }[plain];
}

function decode(encoding, data) {
  if (encoding === 1) {
    const big = data[0] === 0xfe && data[1] === 0xff;
    return new TextDecoder(big ? 'utf-16be' : 'utf-16le').decode(data);
  }
  if (encoding === 2) return new TextDecoder('utf-16be').decode(data);
  return new TextDecoder(encoding === 3 ? 'utf-8' : 'windows-1252').decode(data);
}

/** The strings in a frame from `start`, which have a zero character between them. */
function id3Strings(frame, first = 1) {
  const [encoding] = frame;
  const wide = encoding === 1 || encoding === 2;
  const step = wide ? 2 : 1;
  const strings = [];
  let start = first;
  for (let at = first; at <= frame.length; at += step) {
    const isEnd = at + step > frame.length;
    if (isEnd || (frame[at] === 0 && (!wide || frame[at + 1] === 0))) {
      strings.push(decode(encoding, frame.subarray(start, isEnd ? frame.length : at)));
      start = at + step;
    }
  }
  return strings;
}

const id3Text = (frame) => id3Strings(frame).filter((part) => part.trim()).join(', ');

function id3Picture(frame, short) {
  const wide = frame[0] === 1 || frame[0] === 2;
  let at = short ? 4 : frame.indexOf(0, 1) + 1; // the picture's type, as text
  at += 1; // front cover, back cover…
  if (wide) {
    while (at + 1 < frame.length && (frame[at] || frame[at + 1])) at += 2;
    return frame.slice(at + 2);
  }
  while (at < frame.length && frame[at]) at++;
  return frame.slice(at + 1);
}

// ---------- MP4 (MP4, M4A, M4V, MOV)

async function readMp4(file) {
  const moov = await findBox(file, 'moov', 0, file.size);
  const udta = moov && await findBox(file, 'udta', moov.start, moov.end);
  const meta = udta && await findBox(file, 'meta', udta.start, udta.end);
  if (!meta) return {};
  // "meta" starts with 4 empty bytes, except in some MOV files.
  const isPlain = text(await bytes(file, meta.start + 4, meta.start + 8), 0, 4) === 'hdlr';
  const list = await findBox(file, 'ilst', meta.start + (isPlain ? 0 : 4), meta.end);
  if (!list || list.end - list.start > MAX_TAG_BYTES) return {};

  const data = await bytes(file, list.start, list.end);
  const found = {};
  for (const item of boxes(data, 0, data.length)) {
    const parts = [...boxes(data, item.start, item.end)];
    const values = parts.filter(({ type }) => type === 'data').map(({ start, end }) => data.slice(start + 8, end));
    if (!values.length) continue;
    const words = () => values.map((value) => new TextDecoder().decode(value)).join(', ');
    if (item.type === '\u00a9alb') found.program ??= words();
    if (item.type === '\u00a9ART') found.rj ??= words();
    if (item.type === '\u00a9nam') found.title ??= words();
    if (item.type === '\u00a9cmt' || item.type === 'desc') found.description ??= words();
    if (item.type === 'trkn') found.number ??= (values[0][2] << 8) | values[0][3];
    if (item.type === 'covr') found.picture ??= values[0];
    if (item.type === '----') {
      const name = parts.find(({ type }) => type === 'name');
      const field = name && customField(new TextDecoder().decode(data.subarray(name.start + 4, name.end)));
      if (field) found[field] ??= words();
    }
  }
  return found;
}

async function findBox(file, type, start, end) {
  for (let at = start; at + 8 <= end;) {
    const head = await bytes(file, at, at + 16);
    let size = number(head, 0);
    let headerSize = 8;
    if (size === 1) {
      size = number(head, 8) * 2 ** 32 + number(head, 12);
      headerSize = 16;
    }
    if (size === 0) size = end - at;
    if (size < headerSize) return null;
    if (text(head, 4, 8) === type) return { start: at + headerSize, end: Math.min(at + size, end) };
    at += size;
  }
  return null;
}

function* boxes(data, start, end) {
  for (let at = start; at + 8 <= end;) {
    const size = number(data, at);
    if (size < 8 || at + size > end) return;
    yield { type: text(data, at + 4, at + 8), start: at + 8, end: at + size };
    at += size;
  }
}
