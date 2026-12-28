import page from './page.html';
import pageStyle from './page.css';
import pageScript from './page.client.js';
import tagsScript from './tags.client.js';
import foldersScript from './folders.client.js';
import {
  BadRequest, IMAGE_TYPES, addAlbums, findAlbum, findProgram, idFor, isMediaKey, isPictureKey,
  mediaPlace, mediaType, newEntry, newProgram, programFolders, readCatalog, readFoundAlbums,
  sortAlbums, usedPaths, withAlbumDetails, withDetails, withNewPaths, withProgramDetails,
} from './details.js';

const CATALOG = 'catalog.json';
// Cloudflare's free plan takes 100 MB per request, so files travel in parts.
const PART_BYTES = 10 * 1024 * 1024;
const MAX_FILE_BYTES = 5 * 1024 ** 3;
// Up to this size a file is copied in one go.
const MAX_SINGLE_COPY_BYTES = 300 * 1024 * 1024;
const KEEP_CACHED = 'public, max-age=31536000';
const NOT_THERE_YET = new Headers({ 'if-none-match': '*' });
const MAX_ARTWORK_BYTES = 5 * 1024 * 1024;

class Conflict extends Error {}

export default {
  async fetch(request, env, ctx) {
    // Cloudflare Access sets this after sign-in. Without it nobody gets in,
    // so forgetting to turn Access on can't leave the page open.
    if (!ctx.access) {
      return new Response(
        'This page is locked. Turn on Cloudflare Access for this Worker, then sign in.',
        { status: 403, headers: { 'content-type': 'text/plain; charset=utf-8' } },
      );
    }
    const url = new URL(request.url);
    try {
      if (request.method !== 'GET' && request.headers.get('origin') !== url.origin) {
        return json({ error: 'Open the upload page and try again.' }, 403);
      }
      return await route(request, env, url);
    } catch (error) {
      if (error instanceof BadRequest) return json({ error: error.message }, 400);
      if (error instanceof Conflict) return json({ error: error.message }, 409);
      console.error(error);
      return json({ error: 'Something went wrong. Please try again.' }, 500);
    }
  },
};

async function route(request, env, url) {
  const bucket = env.BUCKET;
  const path = url.pathname;
  const call = `${request.method} ${path}`;
  const episodeId = decodeId(path.match(/^\/api\/episodes\/([^/]+)$/));
  const programId = decodeId(path.match(/^\/api\/programs\/([^/]+)$/));
  const coverId = decodeId(path.match(/^\/api\/programs\/([^/]+)\/cover$/));

  const albumId = decodeId(path.match(/^\/api\/albums\/([^/]+)$/));
  const albumCoverId = decodeId(path.match(/^\/api\/albums\/([^/]+)\/cover$/));

  if (call === 'GET /') return serve(page, 'text/html');
  if (call === 'GET /page.css') return serve(pageStyle, 'text/css');
  if (call === 'GET /page.js') return serve(pageScript, 'text/javascript');
  if (call === 'GET /tags.js') return serve(tagsScript, 'text/javascript');
  if (call === 'GET /folders.js') return serve(foldersScript, 'text/javascript');

  if (call === 'GET /api/state') {
    const { catalog } = await loadCatalog(bucket);
    return json({
      programs: catalog.programs, albums: catalog.albums, episodes: catalog.episodes,
      folders: programFolders(catalog.programs), partBytes: PART_BYTES,
    });
  }

  // Pictures already in the bucket, so the page can show them.
  if (call === 'GET /api/picture') {
    const key = url.searchParams.get('key') ?? '';
    const object = /\.(jpe?g|png|webp)$/i.test(key) ? await bucket.get(key) : null;
    if (!object) return json({ error: 'Not found.' }, 404);
    const type = /png$/i.test(key) ? 'image/png' : /webp$/i.test(key) ? 'image/webp' : 'image/jpeg';
    return new Response(object.body, {
      headers: { 'content-type': type, 'cache-control': 'private, max-age=86400', 'x-content-type-options': 'nosniff' },
    });
  }

  // Everything in the bucket, up to 1,000 files at a time.
  if (call === 'GET /api/files') {
    const page = await bucket.list({
      cursor: url.searchParams.get('cursor') || undefined, include: ['customMetadata'],
    });
    return json({
      files: page.objects.map(({ key, size, etag, customMetadata: { copyOf, copiedFrom, upload } = {} }) =>
        ({ key, size, etag, copyOf, copiedFrom, uploaded: upload ? true : undefined })),
      cursor: page.truncated ? page.cursor : null,
    });
  }

  // Part of a recording, so the page can read its length and tags.
  if (call === 'GET /api/media') {
    const key = url.searchParams.get('key') ?? '';
    const { contentType } = mediaType(key);
    const range = request.headers.get('range')?.match(/^bytes=(\d+)-(\d*)$/);
    const head = await bucket.head(key);
    if (!head) return json({ error: 'Not found.' }, 404);
    const start = Number(range?.[1] ?? 0);
    const end = Math.min(range?.[2] ? Number(range[2]) : Infinity, head.size - 1);
    const headers = { 'content-type': contentType, 'accept-ranges': 'bytes', 'cache-control': 'private, max-age=3600', 'x-content-type-options': 'nosniff' };
    if (start > end) return new Response(null, { status: 416, headers: { ...headers, 'content-range': `bytes */${head.size}` } });
    const object = await bucket.get(key, { range: { offset: start, length: end - start + 1 } });
    if (!object) return json({ error: 'Not found.' }, 404);
    headers['content-length'] = String(end - start + 1);
    if (range) headers['content-range'] = `bytes ${start}-${end}/${head.size}`;
    return new Response(object.body, { status: range ? 206 : 200, headers });
  }

  if (call === 'POST /api/albums') {
    const found = await readFoundAlbums((await readBody(request)).albums);
    await changeCatalog(bucket, (catalog) => ({ catalog: addAlbums(catalog, found) }));
    return json({});
  }

  if (albumId && request.method === 'PUT') {
    const { form } = await readBody(request);
    return json(await changeAlbum(bucket, albumId, (album) => withAlbumDetails(album, form ?? {})));
  }

  if (albumId && request.method === 'DELETE') {
    // The files stay in the bucket. Files that are also in a program stay there.
    return json(await changeCatalog(bucket, (catalog) => {
      findAlbum(catalog.albums, albumId);
      const albums = catalog.albums.filter((album) => album?.id !== albumId);
      const episodes = catalog.episodes.flatMap((episode) => {
        if (episode?.albumId !== albumId) return [episode];
        const { albumId: _, ...rest } = episode;
        return episode.programId ? [rest] : [];
      });
      return { catalog: { ...catalog, albums, episodes }, result: {} };
    }));
  }

  if (albumCoverId && request.method === 'PUT') {
    const { catalog } = await loadCatalog(bucket);
    findAlbum(catalog.albums, albumCoverId);
    const artwork = await savePicture(bucket, request, `Thumbnails/Albums/${crypto.randomUUID()}`);
    return json(await changeAlbum(bucket, albumCoverId, (album) => ({ ...album, artwork })));
  }

  if (call === 'POST /api/lengths') {
    const lengths = new Map(Object.entries((await readBody(request)).lengths ?? {})
      .filter(([, seconds]) => Number.isFinite(seconds) && seconds >= 1));
    return json(await changeCatalog(bucket, (catalog) => ({
      catalog: {
        ...catalog,
        episodes: catalog.episodes.map((episode) => (lengths.has(episode?.id)
          ? { ...episode, durationSeconds: Math.round(lengths.get(episode.id)) } : episode)),
      },
      result: {},
    })));
  }

  if (call === 'POST /api/uploads') {
    const { fileName, size, programId: id, date } = await readBody(request);
    const { contentType } = mediaType(fileName);
    if (!(size > 0)) throw new BadRequest('This file is empty.');
    if (size > MAX_FILE_BYTES) throw new BadRequest('This file is larger than 5 GB.');
    const { catalog } = await loadCatalog(bucket);
    const { id: found } = findProgram(catalog.programs, id);
    const key = await freeKey(bucket, mediaPlace(fileName, programFolders(catalog.programs)[found], date));
    // Tells this upload's file from another one with the same name.
    const token = crypto.randomUUID();
    const upload = await bucket.createMultipartUpload(key, {
      httpMetadata: { contentType, cacheControl: KEEP_CACHED }, customMetadata: { upload: token },
    });
    return json({ key: upload.key, uploadId: upload.uploadId, token });
  }

  if (call === 'PUT /api/uploads/part') {
    const part = Number(url.searchParams.get('part'));
    const length = Number(request.headers.get('content-length'));
    if (!Number.isInteger(part) || part < 1 || part > 10000 || !(length > 0) || length > PART_BYTES) {
      throw new BadRequest('This part of the file is not valid.');
    }
    const upload = resume(bucket, url.searchParams.get('key'), url.searchParams.get('uploadId'));
    return json(await upload.uploadPart(part, request.body));
  }

  if (call === 'POST /api/uploads/complete') {
    const { key, uploadId, token, parts, size } = await readBody(request);
    const upload = resume(bucket, key, uploadId);
    // The first try may have worked and only its answer got lost.
    let object = await bucket.head(key);
    if (object && object.customMetadata?.upload !== token) {
      throw new Conflict('Someone just uploaded a file with the same name. Please try again.');
    }
    object ??= await upload.complete(parts);
    if (object.size !== size) {
      await bucket.delete(key);
      throw new BadRequest('The file did not arrive complete. Please upload it again.');
    }
    return json({ key, size: object.size });
  }

  if (call === 'POST /api/uploads/cancel') {
    const { key, uploadId } = await readBody(request);
    await resume(bucket, key, uploadId).abort();
    return json({});
  }

  if (call === 'POST /api/artwork') {
    const program = url.searchParams.get('program');
    // A file in an album may have no program.
    let folder = 'Albums';
    if (program) {
      const { programs } = (await loadCatalog(bucket)).catalog;
      folder = programFolders(programs)[findProgram(programs, program).id];
    }
    return json({ key: await savePicture(bucket, request, `Thumbnails/${folder}/${crypto.randomUUID()}`) });
  }

  // Organizing: a file is copied to its new place and checked, then the
  // catalog names the new place, and the old copy goes only when asked for.
  if (call === 'POST /api/copies') {
    const { from, to } = await readBody(request);
    checkCopy(from, to);
    const source = await bucket.get(from);
    if (!source) throw new BadRequest('The file is no longer in the bucket. Check the bucket again.');
    const there = await bucket.head(to);
    if (there) {
      await source.body.cancel();
      if (!isCopyOf(there, source)) throw new Conflict('There is already another file with the new name. Check the bucket again.');
      return json({ done: true, same: there.etag === source.etag, size: source.size });
    }
    const options = {
      httpMetadata: {
        ...source.httpMetadata,
        contentType: isMediaKey(to) ? mediaType(to).contentType : source.httpMetadata?.contentType,
        cacheControl: source.httpMetadata?.cacheControl ?? KEEP_CACHED,
      },
      customMetadata: {
        copyOf: source.etag,
        // A file that moves twice remembers both old places.
        copiedFrom: [...(source.customMetadata?.copiedFrom?.split(',') ?? []), await idFor(from)].slice(-20).join(','),
      },
    };
    const { md5 } = source.checksums;
    if (md5 && source.size <= MAX_SINGLE_COPY_BYTES) {
      // R2 refuses the copy if it doesn't match the original's checksum.
      const copy = await bucket.put(to, source.body, { ...options, md5, onlyIf: NOT_THERE_YET });
      if (!copy) throw new Conflict('There is already another file with the new name. Check the bucket again.');
      return json({ done: true, same: copy.size === source.size, size: source.size });
    }
    await source.body.cancel();
    const { uploadId } = await bucket.createMultipartUpload(to, options);
    return json({ uploadId, size: source.size });
  }

  if (call === 'POST /api/copies/part') {
    const { from, to, uploadId, part } = await readBody(request);
    checkCopy(from, to);
    if (!Number.isInteger(part) || part < 1 || part > 10000) throw new BadRequest('This part of the file is not valid.');
    const object = await bucket.get(from, { range: { offset: (part - 1) * PART_BYTES, length: PART_BYTES } });
    if (!object) throw new BadRequest('The file is no longer in the bucket. Check the bucket again.');
    return json(await bucket.resumeMultipartUpload(to, uploadId).uploadPart(part, object.body));
  }

  if (call === 'POST /api/copies/complete') {
    const { from, to, uploadId, parts } = await readBody(request);
    checkCopy(from, to);
    const [source, there] = await Promise.all([bucket.head(from), bucket.head(to)]);
    if (!source || (there && !isCopyOf(there, source))) {
      throw new Conflict('The files changed during the copy. Check the bucket again.');
    }
    const copy = there ?? await bucket.resumeMultipartUpload(to, uploadId).complete(parts);
    // Parts of another size give another etag. Then the page compares the files.
    return json({ same: copy.etag === source.etag && copy.size === source.size, size: source.size });
  }

  // A copy that is not the same as its original, or was not finished.
  if (call === 'POST /api/copies/discard') {
    const { from, to, uploadId } = await readBody(request);
    checkCopy(from, to);
    if (uploadId) await bucket.resumeMultipartUpload(to, uploadId).abort();
    else {
      const [{ catalog }, source, copy] = await Promise.all([loadCatalog(bucket), bucket.head(from), bucket.head(to)]);
      if (source && copy && isCopyOf(copy, source) && !usedPaths(catalog).has(to)) await bucket.delete(to);
    }
    return json({});
  }

  if (call === 'POST /api/moves') {
    const moves = readPairs(await readBody(request));
    await Promise.all(moves.map(async ({ from, to }) => {
      checkCopy(from, to);
      const [source, copy] = await Promise.all([bucket.head(from), bucket.head(to)]);
      if (!source || !copy || !isCopyOf(copy, source)) throw new BadRequest(`The copy of ${from} is not complete. Check the bucket again.`);
    }));
    const paths = new Map(moves.map(({ from, to }) => [from, to]));
    return json(await changeCatalog(bucket, (catalog) => ({ catalog: withNewPaths(catalog, paths), result: {} })));
  }

  if (call === 'POST /api/old-copies/delete') {
    const pairs = readPairs(await readBody(request));
    const used = usedPaths((await loadCatalog(bucket)).catalog);
    // Checked again here, whatever the page says: the app must use the new
    // file, not the old one, and the new one must be made from the old one.
    const safe = await Promise.all(pairs.map(async ({ from, to }) => {
      if (typeof from !== 'string' || used.has(from) || !used.has(to)) return false;
      const [old, copy, id] = await Promise.all([bucket.head(from), bucket.head(to), idFor(from)]);
      return Boolean(old && copy && isCopyOf(copy, old) && copy.customMetadata.copiedFrom?.split(',').includes(id));
    }));
    const deleted = pairs.filter((_, index) => safe[index]).map(({ from }) => from);
    if (deleted.length) await bucket.delete(deleted);
    return json({ deleted });
  }

  if (call === 'POST /api/episodes') {
    const { file, durationSeconds, form, found } = await readBody(request);
    if (!isMediaKey(file)) throw new BadRequest('The file address is not valid.');
    const object = await bucket.head(file);
    if (!object) throw new BadRequest('The file is not in the bucket. Please upload it again.');
    const random = randomId();
    return json(await changeCatalog(bucket, (catalog) => {
      const { episodes, programs } = catalog;
      // Saving again after a lost answer must not list it twice.
      const existing = episodes.find((episode) => episode?.file === file);
      if (existing) return { catalog, result: existing };
      const entry = newEntry({
        file, sizeBytes: object.size, durationSeconds, form: form ?? {}, programs, random, found: found === true,
      });
      return { catalog: { ...catalog, episodes: [entry, ...episodes] }, result: entry };
    }));
  }

  if (episodeId && request.method === 'PUT') {
    const { form } = await readBody(request);
    return json(await changeCatalog(bucket, (catalog) => {
      const { episodes, programs } = catalog;
      const index = findEpisode(episodes, episodeId);
      const result = withDetails(episodes[index], form ?? {}, programs);
      return { catalog: { ...catalog, episodes: episodes.with(index, result) }, result };
    }));
  }

  if (episodeId && request.method === 'DELETE') {
    // Only the entry goes. The file stays in the bucket.
    return json(await changeCatalog(bucket, (catalog) => {
      const index = findEpisode(catalog.episodes, episodeId);
      return { catalog: { ...catalog, episodes: catalog.episodes.toSpliced(index, 1) }, result: {} };
    }));
  }

  if (call === 'POST /api/programs') {
    const { form } = await readBody(request);
    return json(await changeCatalog(bucket, (catalog) => {
      const result = newProgram(form ?? {}, catalog.programs);
      return { catalog: { ...catalog, programs: [...catalog.programs, result] }, result };
    }));
  }

  if (programId && request.method === 'PUT') {
    const { form } = await readBody(request);
    return json(await changeProgram(bucket, programId, (program, programs) =>
      withProgramDetails(program, form ?? {}, programs)));
  }

  if (programId && request.method === 'DELETE') {
    return json(await changeCatalog(bucket, (catalog) => {
      findProgram(catalog.programs, programId);
      if (catalog.episodes.some((episode) => episode?.programId === programId)) {
        throw new BadRequest('This program still has recordings. Remove them or move them to another program first.');
      }
      const programs = catalog.programs.filter((program) => program?.id !== programId);
      return { catalog: { ...catalog, programs }, result: {} };
    }));
  }

  if (coverId && request.method === 'PUT') {
    const { programs } = (await loadCatalog(bucket)).catalog;
    const folder = programFolders(programs)[findProgram(programs, coverId).id];
    // A new name each time, because phones keep a picture they have seen.
    const artwork = await savePicture(bucket, request, `Thumbnails/${folder}/cover-${randomId()}`);
    return json(await changeProgram(bucket, coverId, (program) => ({ ...program, artwork })));
  }

  return json({ error: 'Not found.' }, 404);
}

function findEpisode(episodes, id) {
  const index = episodes.findIndex((episode) => episode?.id === id);
  if (index < 0) throw new BadRequest('This recording is no longer in the list. Reload the page.');
  return index;
}

const decodeId = (match) => match && decodeURIComponent(match[1]);

async function savePicture(bucket, request, name) {
  const type = request.headers.get('content-type');
  if (!Object.hasOwn(IMAGE_TYPES, type)) throw new BadRequest('Choose a JPG, PNG or WebP picture.');
  const length = Number(request.headers.get('content-length'));
  if (!(length > 0 && length <= MAX_ARTWORK_BYTES)) {
    throw new BadRequest('The picture is larger than 5 MB.');
  }
  const key = `${name}.${IMAGE_TYPES[type]}`;
  await bucket.put(key, request.body, {
    httpMetadata: { contentType: type, cacheControl: KEEP_CACHED },
  });
  return key;
}

function changeProgram(bucket, id, change) {
  return changeCatalog(bucket, (catalog) => {
    const { programs } = catalog;
    const program = findProgram(programs, id);
    const result = change(program, programs);
    return { catalog: { ...catalog, programs: programs.with(programs.indexOf(program), result) }, result };
  });
}

function changeAlbum(bucket, id, change) {
  return changeCatalog(bucket, (catalog) => {
    const result = change(findAlbum(catalog.albums, id));
    const albums = sortAlbums(catalog.albums.map((album) => (album?.id === id ? result : album)));
    return { catalog: { ...catalog, albums }, result };
  });
}

async function loadCatalog(bucket) {
  const current = await readJson(bucket, CATALOG);
  return { catalog: readCatalog(current ? current.value : { version: 1, episodes: [] }), etag: current?.etag };
}

/**
 * Reads catalog.json, changes it and writes it back, but only if nobody else
 * wrote it in between. If they did, starts again from their version.
 */
async function changeCatalog(bucket, change) {
  for (let attempt = 0; attempt < 6; attempt++) {
    if (attempt > 0) await new Promise((done) => setTimeout(done, 400 * attempt + Math.random() * 400));
    const { catalog, etag } = await loadCatalog(bucket);
    const { catalog: next, result } = change(catalog);
    if (next === catalog) return result;
    try {
      if (await writeJson(bucket, CATALOG, next, etag)) return result;
    } catch (error) {
      // R2 takes one write a second to the same file.
      console.warn(error);
    }
  }
  throw new Conflict('The list is busy. Please try again.');
}

async function readJson(bucket, key) {
  const object = await bucket.get(key);
  return object && { value: await object.json(), etag: object.etag };
}

/** Null if the file is no longer the version that `etag` names. */
function writeJson(bucket, key, value, etag) {
  // Without spaces, because every phone downloads the whole file.
  return bucket.put(key, JSON.stringify(value), {
    onlyIf: etag ? { etagMatches: etag } : NOT_THERE_YET,
    httpMetadata: { contentType: 'application/json; charset=utf-8', cacheControl: 'no-cache' },
  });
}

function resume(bucket, key, uploadId) {
  if (!isMediaKey(key) || typeof uploadId !== 'string' || !uploadId) {
    throw new BadRequest('This upload is not valid. Please start again.');
  }
  return bucket.resumeMultipartUpload(key, uploadId);
}

/** The first name that no file has yet: "Talk.mp3", then "Talk (2).mp3". */
async function freeKey(bucket, { start, end }) {
  for (let number = 1; number <= 50; number++) {
    const key = number === 1 ? `${start}${end}` : `${start} (${number})${end}`;
    if (!await bucket.head(key)) return key;
  }
  throw new BadRequest('Too many files have this name. Rename the file and try again.');
}

const isCopyOf = (copy, source) => copy.customMetadata?.copyOf === source.etag && copy.size === source.size;

const endingOf = (key) => key.split('.').pop().toLowerCase();

function checkCopy(from, to) {
  if (typeof from !== 'string' || from === to || !(isMediaKey(to) || isPictureKey(to)) || endingOf(from) !== endingOf(to)) {
    throw new BadRequest('This move is not valid. Check the bucket again.');
  }
}

function readPairs({ files }) {
  if (!Array.isArray(files) || !files.length || files.length > 20) throw new BadRequest('The request is not valid.');
  return files.map((pair) => ({ from: pair?.from, to: pair?.to }));
}

async function readBody(request) {
  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') throw new BadRequest('The request is not valid.');
  return body;
}

const randomId = () => crypto.randomUUID().slice(0, 8);

const json = (value, status = 200) =>
  Response.json(value, { status, headers: { 'cache-control': 'no-store' } });

function serve(content, type) {
  return new Response(content, {
    headers: {
      'content-type': `${type}; charset=utf-8`,
      'cache-control': 'no-store',
      'content-security-policy':
        "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; "
        + "media-src 'self' blob:; img-src 'self' blob:; base-uri 'none'; form-action 'none'; "
        + "frame-ancestors 'none'",
      'referrer-policy': 'same-origin',
      'x-content-type-options': 'nosniff',
    },
  });
}
