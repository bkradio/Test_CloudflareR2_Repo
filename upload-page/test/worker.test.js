// Runs the real Worker against a pretend bucket on this computer.
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { getPlatformProxy, unstable_startWorker } from 'wrangler';

const live = [
  { id: 'jpmak-2019-03-16', title: 'Introduction', file: 'Audio/16-03-2019 Introduction JPMAK.mp3', programme: 'JPMAK', date: '2019-03-16', sizeBytes: 28045999, durationSeconds: 1168, futureField: { keep: true } },
];
const form = { programId: 'jpmak', title: ' युवा मंच ', rj: 'Asha, Ravi', date: '2026-12-01', time: '09:00', description: '', album: '', downloadable: true };

let worker, origin, dir, proxy;

async function start(config) {
  const started = await unstable_startWorker({
    config, dev: { persist: dir, server: { port: 0 }, inspector: false, watch: false, logLevel: 'error' },
  });
  await started.ready;
  return started;
}

before(async () => {
  dir = mkdtempSync(join(tmpdir(), 'upload-page-'));
  worker = await start('wrangler.dev.jsonc');
  origin = (await worker.url).origin;
  proxy = await getPlatformProxy({ configPath: 'wrangler.dev.jsonc', persist: { path: join(dir, 'v3') } });
});
after(async () => {
  await proxy?.dispose();
  await worker?.dispose();
  rmSync(dir, { recursive: true, force: true });
});

async function call(method, path, body, headers = {}) {
  const raw = body instanceof Uint8Array;
  const response = await fetch(origin + path, {
    method,
    headers: { origin, ...(body && !raw && { 'content-type': 'application/json' }), ...headers },
    body: raw ? body : body && JSON.stringify(body),
  });
  return { status: response.status, body: await response.json() };
}
const state = async () => (await call('GET', '/api/state')).body;

async function uploadFile(fileName, bytes, partBytes = 10 * 1024 * 1024) {
  const { body: { key, uploadId, token } } = await call('POST', '/api/uploads', { fileName, size: bytes.length, ...form });
  const parts = [];
  for (let start = 0; start < bytes.length; start += partBytes) {
    const query = new URLSearchParams({ key, uploadId, part: parts.length + 1 });
    const { status, body } = await call('PUT', `/api/uploads/part?${query}`, bytes.subarray(start, start + partBytes));
    assert.equal(status, 200);
    parts.push(body);
  }
  return { key, uploadId, token, parts, size: bytes.length };
}

test('a first recording creates the catalog, in the fields the app reads', async () => {
  const made = await call('POST', '/api/programs', { form: { name: 'JPMAK', rj: 'Asha', broadcastTime: '09:00' } });
  assert.deepEqual(made.body, { id: 'jpmak', name: 'JPMAK', rj: 'Asha', broadcastTime: '09:00' });
  const bytes = new Uint8Array(12 * 1024 * 1024).fill(7);
  const upload = await uploadFile('01-12-2026 Yuva #1.MP3', bytes);
  assert.equal(upload.key, 'Audio/JPMAK/2026/01-12-2026 Yuva 1.mp3');
  assert.equal((await call('POST', '/api/uploads/complete', upload)).status, 200);
  // The page may ask again if the first answer got lost.
  assert.equal((await call('POST', '/api/uploads/complete', upload)).status, 200);

  const first = await call('POST', '/api/episodes', { file: upload.key, durationSeconds: 61.6, form });
  const second = await call('POST', '/api/episodes', { file: upload.key, durationSeconds: 61.6, form });
  assert.deepEqual(second.body, first.body);

  const { episodes } = await state();
  assert.equal(episodes.length, 1);
  assert.match(episodes[0].id, /^jpmak-2026-12-01-[0-9a-f]{8}$/);
  assert.deepEqual({ ...episodes[0], id: 'x' }, {
    id: 'x', title: 'युवा मंच', kind: 'audio', file: upload.key, sizeBytes: bytes.length,
    durationSeconds: 62, programId: 'jpmak', rj: 'Asha, Ravi',
    broadcastAt: '2026-12-01T09:00', downloadable: true,
  });
});

test('the first catalog gets programs, and an edit keeps unknown fields', async () => {
  await seed({ version: 1, note: 'keep me', episodes: live });
  const { programs } = await state();
  assert.deepEqual(programs.map(({ id, group }) => [id, group]), [
    ['suprabhat', 'Weekdays'], ['yuva-manch', 'Weekdays'], ['sahaj-swasthya', 'Weekdays'], ['sapno-ki-sair', 'Weekdays'],
    ['hamrahi', 'Weekends'], ['career-options', 'Weekends'], ['nayi-duniya', 'Weekends'],
    ['adhyatmikata-se-sampurnata-ki-aur', 'Series'], ['ek-geet-ek-naara', 'Series'],
    ['jpmak', undefined],
  ]);
  const { status } = await call('PUT', '/api/episodes/jpmak-2019-03-16', {
    form: { ...form, title: 'Introduction', rj: 'Asha', date: '2019-03-16', time: '' },
  });
  assert.equal(status, 200);
  const catalog = await stored();
  assert.equal(catalog.note, 'keep me');
  assert.deepEqual(catalog.programs, programs);
  const { date, programme, ...rest } = live[0];
  assert.deepEqual(catalog.episodes, [
    { ...rest, programId: 'jpmak', rj: 'Asha', broadcastAt: '2019-03-16', downloadable: true },
  ]);
});

test('a recording names its RJ only when it is not the program’s', async () => {
  await seed({ version: 1, programs: [{ id: 'jpmak', name: 'JPMAK', rj: 'Asha' }], episodes: live });
  const save = async (rj) => (await call('PUT', '/api/episodes/jpmak-2019-03-16', { form: { ...form, rj } })).body.rj;
  assert.equal(await save('Ravi'), 'Ravi');
  assert.equal(await save('Asha'), undefined);
});

test('programs keep their id, refuse repeats, and stay while they have recordings', async () => {
  // Has a group already, so the starter programs stay out.
  await seed({ version: 1, programs: [{ id: 'jpmak', name: 'JPMAK', group: 'Series' }], episodes: live });
  const add = (name) => call('POST', '/api/programs', { form: { name } });
  assert.equal((await add('युवा मंच')).body.id, 'program-1');
  assert.equal((await add('महिला')).body.id, 'program-2');
  assert.equal((await add('JP-MAK')).body.id, 'jp-mak');
  assert.equal((await add('jpmak ')).status, 400);
  const renamed = await call('PUT', '/api/programs/jpmak', { form: { name: 'Jaago', group: 'Series', rj: 'Asha', broadcastTime: '09:00' } });
  assert.deepEqual(renamed.body, { id: 'jpmak', name: 'Jaago', group: 'Series', rj: 'Asha', broadcastTime: '09:00' });
  assert.equal((await call('PUT', '/api/programs/jpmak', { form: { name: 'Jaago', broadcastTime: '9' } })).status, 400);
  assert.equal((await call('DELETE', '/api/programs/jpmak')).status, 400);
  assert.equal((await call('DELETE', '/api/programs/program-1')).status, 200);
  assert.deepEqual((await stored()).programs.map(({ id }) => id), ['jpmak', 'program-2', 'jp-mak']);
  assert.equal((await stored()).episodes[0].file, live[0].file);
});

test('each new thumbnail gets a new address', async () => {
  const cover = (type) => call('PUT', '/api/programs/jpmak/cover', new Uint8Array(50).fill(1), { 'content-type': type });
  const first = (await cover('image/png')).body.artwork;
  const second = (await cover('image/jpeg')).body.artwork;
  assert.match(first, /^Thumbnails\/Jaago\/cover-[0-9a-f]{8}\.png$/);
  assert.match(second, /^Thumbnails\/Jaago\/cover-[0-9a-f]{8}\.jpg$/);
  assert.equal((await stored()).programs.find(({ id }) => id === 'jpmak').artwork, second);
  assert.equal((await fetch(`${origin}/api/picture?key=${second}`)).headers.get('content-type'), 'image/jpeg');
  assert.equal((await fetch(`${origin}/api/picture?key=catalog.json`)).status, 404);
  assert.equal((await cover('text/html')).status, 400);
});

test('uploads at the same moment all reach the catalog', async () => {
  await seed({ version: 1, episodes: live });
  const files = await Promise.all(['a.mp3', 'b.mp3', 'c.mp4'].map(async (name) => {
    const upload = await uploadFile(name, new Uint8Array(2000).fill(1));
    await call('POST', '/api/uploads/complete', upload);
    return upload.key;
  }));
  const saved = await Promise.all(files.map((file) => call('POST', '/api/episodes', { file, form })));
  assert.deepEqual(saved.map(({ status }) => status), [200, 200, 200]);
  const { episodes } = await stored();
  assert.equal(episodes.length, 4);
  assert.deepEqual(new Set(episodes.slice(0, 3).map(({ file }) => file)), new Set(files));
  assert.equal(episodes.find(({ file }) => file.startsWith('Video/JPMAK/')).kind, 'video');
  assert.equal(episodes[3].file, live[0].file);
});

test('removing takes out the entry but keeps the file', async () => {
  const [first] = (await stored()).episodes;
  assert.equal((await call('DELETE', `/api/episodes/${first.id}`)).status, 200);
  assert.ok(!(await stored()).episodes.some(({ id }) => id === first.id));
  assert.equal((await call('POST', '/api/episodes', { file: first.file, form })).status, 200);
});

test('a damaged catalog is never overwritten', async () => {
  const upload = await uploadFile('a.mp3', new Uint8Array(10).fill(1));
  await call('POST', '/api/uploads/complete', upload);
  for (const bad of ['{"version": 1, "episodes": [', '{"version": 2, "episodes": []}']) {
    await seed(bad);
    assert.equal((await call('POST', '/api/episodes', { file: upload.key, form })).status, 500);
    assert.equal(await storedText(), bad);
  }
  await seed({ version: 1, episodes: live });
});

test('an incomplete file is refused', async () => {
  const upload = await uploadFile('short.mp3', new Uint8Array(100).fill(1));
  assert.equal((await call('POST', '/api/uploads/complete', { ...upload, size: 200 })).status, 400);
  assert.equal((await call('POST', '/api/episodes', { file: upload.key, form })).status, 400);
});

test('bad requests are refused', async () => {
  const refused = [
    ['POST', '/api/uploads', { ...form, fileName: 'page.html', size: 10 }],
    ['POST', '/api/uploads', { ...form, fileName: 'a.mp3', size: 0 }],
    ['POST', '/api/uploads', { ...form, fileName: 'a.mp3', size: 10, programId: '../x' }],
    ['POST', '/api/uploads/complete', { key: 'catalog.json', uploadId: 'x', parts: [], size: 1 }],
    ['POST', '/api/episodes', { file: 'catalog.json', form }],
    ['PUT', '/api/episodes/jpmak-2019-03-16', { form: { ...form, title: ' ' } }],
    ['PUT', '/api/episodes/jpmak-2019-03-16', { form: { ...form, date: '2026-02-30' } }],
    ['PUT', '/api/episodes/jpmak-2019-03-16', { form: { ...form, time: '25:00' } }],
    ['PUT', '/api/episodes/jpmak-2019-03-16', { form: { ...form, artwork: '../x.png' } }],
    ['PUT', '/api/episodes/jpmak-2019-03-16', { form: { ...form, number: '1.5' } }],
    ['POST', '/api/copies', { from: live[0].file, to: 'catalog.json' }],
    ['POST', '/api/copies', { from: 'catalog.json', to: 'Audio/JPMAK/a.mp3' }],
    ['POST', '/api/moves', { files: [] }],
    ['POST', '/api/uploads', { ...form, fileName: 'a.mp3', size: 10, date: '2026-02-30' }],
    ['POST', '/api/copies', { from: live[0].file, to: 'Audio/JPMAK/other/a.mp3' }],
    ['PUT', '/api/episodes/nobody', { form }],
  ];
  for (const [method, path, body] of refused) {
    assert.equal((await call(method, path, body)).status, 400, JSON.stringify(body));
  }
  // Another website can't use a signed-in person's browser to change things.
  assert.equal((await call('DELETE', '/api/episodes/jpmak-2019-03-16', undefined, { origin: 'https://example.com' })).status, 403);
});

test('a recording can have a number, guest and thumbnail, and no date', async () => {
  await seed({ version: 1, episodes: live });
  const send = (type, program = 'jpmak') =>
    call('POST', `/api/artwork?program=${program}`, new Uint8Array(50).fill(1), { 'content-type': type });
  const { body: { key: artwork } } = await send('image/png');
  assert.match(artwork, /^Thumbnails\/JPMAK\/[a-z0-9-]+\.png$/);
  assert.equal((await send('text/html')).status, 400);
  assert.equal((await send('image/png', 'nobody')).status, 400);

  const details = { ...form, date: '', number: '12', guest: 'Dr Mehta', title: 'Équality', artwork };
  const { body: { key, uploadId, token } } = await call('POST', '/api/uploads', { fileName: 'guest.mp3', size: 5, ...details });
  assert.equal(key, 'Audio/JPMAK/guest.mp3'); // no date, so no year
  assert.equal((await call('POST', '/api/episodes', { file: 'Audio/JPMAK/x.mp3', form: { ...details, number: '' } })).status, 400);
  const part = await call('PUT', `/api/uploads/part?${new URLSearchParams({ key, uploadId, part: 1 })}`, new Uint8Array(5));
  await call('POST', '/api/uploads/complete', { key, uploadId, token, parts: [part.body], size: 5 });
  const { body } = await call('POST', '/api/episodes', { file: key, form: details });
  assert.equal(body.number, 12);
  assert.equal(body.guest, 'Dr Mehta');
  assert.equal(body.artwork, artwork);
  assert.ok(!('broadcastAt' in body) && !('description' in body));
});

test('a scan adds folders as albums once, and touches nothing else', async () => {
  await seed({ version: 1, episodes: live });
  const folder = 'Albums/Om & शांति #1';
  const keys = [`${folder}/1 Dawn 100%.mp3`, `${folder}/2 Light?.mp3`];
  for (const key of keys) await proxy.env.BUCKET.put(key, 'abcdefghij');
  const listed = (await call('GET', '/api/files')).body.files;
  assert.ok(keys.every((key) => listed.some((file) => file.key === key && file.size === 10)));

  const album = { folder, name: 'Om', files: keys.map((key, index) => ({ key, size: 10, title: `T${index}`, number: index + 1 })) };
  const add = (albums) => call('POST', '/api/albums', { albums });
  assert.equal((await add([{ ...album, files: album.files.slice(0, 1) }])).status, 200);
  assert.equal((await add([album])).status, 200);
  const { albums, episodes } = await stored();
  assert.deepEqual(albums, [{ id: albums[0].id, name: 'Om', folder }]);
  assert.equal(episodes.length, 3);
  assert.equal(episodes[0].file, live[0].file);
  assert.deepEqual(episodes[2], {
    id: episodes[2].id, albumId: albums[0].id, title: 'T1', kind: 'audio', file: keys[1], sizeBytes: 10, number: 2,
  });

  // The page reads parts of a file, by its exact name.
  const media = await fetch(`${origin}/api/media?${new URLSearchParams({ key: keys[0] })}`, { headers: { range: 'bytes=2-4' } });
  assert.deepEqual([media.status, media.headers.get('content-range'), await media.text()], [206, 'bytes 2-4/10', 'cde']);
  assert.equal((await fetch(`${origin}/api/media?key=catalog.json`)).status, 400);

  await call('POST', '/api/lengths', { lengths: { [episodes[1].id]: 61.7, nobody: 5 } });
  await call('PUT', `/api/albums/${albums[0].id}`, { form: { name: 'New name' } });
  // No program, date or number is needed in an album.
  const edited = await call('PUT', `/api/episodes/${episodes[1].id}`, { form: { title: 'Dawn' } });
  assert.deepEqual([edited.body.title, edited.body.durationSeconds, edited.body.albumId], ['Dawn', 62, albums[0].id]);

  // Removing and scanning again gives the same ids, because phones keep them.
  assert.equal((await call('DELETE', `/api/albums/${albums[0].id}`)).status, 200);
  assert.deepEqual((await stored()).episodes.map(({ file }) => file), [live[0].file]);
  await add([album]);
  assert.deepEqual((await stored()).episodes.slice(1).map(({ id }) => id), episodes.slice(1).map(({ id }) => id));
  assert.equal((await proxy.env.BUCKET.head(keys[0])).size, 10);

  for (const bad of [[], [{ ...album, name: '' }], [{ ...album, files: [{ key: 'catalog.json' }] }], [{ ...album, artwork: 'x.png' }]]) {
    assert.equal((await add(bad)).status, 400);
  }
});

test('a new file never replaces one with the same name', async () => {
  await seed({ version: 1, programs: [{ id: 'jpmak', name: 'JP/MAK: Special', group: 'Series' }], episodes: [] });
  const [first, second] = [await uploadFile('Talk.mp3', new Uint8Array(10).fill(1)), await uploadFile('Talk.mp3', new Uint8Array(10).fill(2))];
  assert.equal(first.key, 'Audio/JP MAK Special/2026/Talk.mp3');
  assert.equal(second.key, first.key); // both started before either finished
  assert.equal((await call('POST', '/api/uploads/complete', first)).status, 200);
  assert.equal((await call('POST', '/api/uploads/complete', second)).status, 409);
  assert.equal((await uploadFile('Talk.mp3', new Uint8Array(10))).key, 'Audio/JP MAK Special/2026/Talk (2).mp3');
  assert.equal((await proxy.env.BUCKET.get(first.key).then((object) => object.bytes()))[0], 1);
});

test('organizing copies, then changes only the paths, then deletes on request', async () => {
  const bucket = proxy.env.BUCKET;
  const from = 'programs/jpmak/audio/2-गीत-1a2b3c4d.mp3';
  const to = 'Audio/JPMAK/2026/2-गीत.mp3';
  const bytes = new Uint8Array(12 * 1024 * 1024).map((_, index) => index % 251);
  await bucket.put(from, bytes, { httpMetadata: { contentType: 'audio/mpeg' } });
  const episodes = [{ ...live[0], id: 'keep-me', file: from, programme: undefined, programId: 'jpmak', artwork: 'programs/jpmak/thumbnails/a.png' }, ...live];
  const catalog = { version: 1, note: 'keep', programs: [{ id: 'jpmak', name: 'JPMAK', group: 'Series' }], episodes };
  await seed(catalog);
  const files = [{ from, to }];
  const remove = async (pairs = files) => (await call('POST', '/api/old-copies/delete', { files: pairs })).body.deleted;

  assert.equal((await call('POST', '/api/moves', { files })).status, 400); // nothing copied yet
  assert.deepEqual((await call('POST', '/api/copies', files[0])).body, { done: true, same: true, size: bytes.length });
  assert.equal((await call('POST', '/api/copies', files[0])).body.same, true); // asking again is harmless
  assert.deepEqual(await remove(), []); // the app still uses the old file
  assert.equal((await call('POST', '/api/moves', { files })).status, 200);
  const after = await stored();
  assert.deepEqual(after.episodes[0], { ...JSON.parse(JSON.stringify(episodes[0])), file: to });
  assert.equal(after.episodes[1].file, live[0].file);
  assert.equal(after.note, 'keep');
  assert.ok(await bucket.head(from));

  // Only a copy's own original can go, and never a file that the app uses.
  await bucket.put('Music/same.mp3', bytes);
  assert.deepEqual(await remove([{ from: 'Music/same.mp3', to }, { from: to, to: from }, { from: 'catalog.json', to }]), []);
  assert.deepEqual(await remove(), [from]);
  assert.equal(await bucket.head(from), null);
  assert.deepEqual(new Uint8Array(await (await bucket.get(to)).arrayBuffer()), bytes);

  // Another file is never replaced.
  await bucket.put('Audio/JPMAK/other.mp3', 'other');
  assert.equal((await call('POST', '/api/copies', { from: 'Music/same.mp3', to: 'Audio/JPMAK/other.mp3' })).status, 409);
});

test('a file sent in parts is copied in parts, and a bad copy can be thrown away', async () => {
  const { body: { id } } = await call('POST', '/api/programs', { form: { name: 'Mera Gaon Mera Anchal' } });
  const upload = await uploadFile('Big.mp3', new Uint8Array(11 * 1024 * 1024).fill(3));
  await call('POST', '/api/uploads/complete', upload);
  const pair = { from: upload.key, to: 'Audio/Mera Gaon Mera Anchal/Big.mp3' };
  const { body: { uploadId, size } } = await call('POST', '/api/copies', pair);
  assert.equal(size, 11 * 1024 * 1024);
  const parts = [];
  for (const part of [1, 2]) parts.push((await call('POST', '/api/copies/part', { ...pair, uploadId, part })).body);
  const complete = () => call('POST', '/api/copies/complete', { ...pair, uploadId, parts });
  assert.deepEqual((await complete()).body, { same: true, size });
  assert.deepEqual((await complete()).body, { same: true, size });
  await call('POST', '/api/copies/discard', pair);
  assert.equal(await proxy.env.BUCKET.head(pair.to), null);
  assert.ok(await proxy.env.BUCKET.head(pair.from));

  // A file that was already in the bucket needs no date or number.
  await proxy.env.BUCKET.put(pair.to, 'abc');
  const { status, body } = await call('POST', '/api/episodes', { file: pair.to, found: true, form: { programId: id, title: 'Big' } });
  assert.equal(status, 200);
  assert.match(body.id, /^mera-gaon-mera-anchal-[0-9a-f]{8}$/);
});

test('without Cloudflare Access nobody gets in', async () => {
  const open = await start('wrangler.jsonc');
  try {
    const { origin: address } = await open.url;
    for (const path of ['/', '/api/state']) {
      assert.equal((await fetch(address + path)).status, 403);
    }
  } finally {
    await open.dispose();
  }
});

// The pretend bucket, read and written directly.
const seed = (value) =>
  proxy.env.BUCKET.put('catalog.json', typeof value === 'string' ? value : JSON.stringify(value));
const storedText = async () => (await proxy.env.BUCKET.get('catalog.json')).text();
const stored = async () => JSON.parse(await storedText());
