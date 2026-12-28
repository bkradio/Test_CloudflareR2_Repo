import assert from 'node:assert/strict';
import { test } from 'node:test';
import { findAlbums, findPlan, placeMoves, strayMove } from '../src/folders.client.js';

const scan = (keys, catalog = {}) =>
  findAlbums(keys.map((key) => ({ key, size: 100 })), { episodes: [], albums: [], ...catalog });
const brief = ({ found }) => found.map(({ name, files }) => [name, files.map(({ title }) => title)]);

test('each folder is an album, by name, with its files in natural order', () => {
  assert.deepEqual(brief(scan([
    'Albums/Om Shanti/10 Peace.mp3', 'Albums/Om Shanti/2 Light.mp3', 'Albums/Om Shanti/1 Dawn.mp3',
    'Albums/गीत/प्रभात.mp3', 'Albums/Album 10/a.mp3', 'Albums/Album 2/a.mp3',
  ])), [
    ['Album 2', ['a']], ['Album 10', ['a']], ['Om Shanti', ['Dawn', 'Light', 'Peace']], ['गीत', ['प्रभात']],
  ]);
});

test('names a folder in an album after both, wherever the albums are', () => {
  const names = (keys) => scan(keys).found.map(({ name }) => name);
  assert.deepEqual(names(['Music/Albums/A/1.mp3', 'Music/Albums/A/Part 2/1.mp3', 'Music/Albums/B/1.mp3', 'Talks/x.mp3']),
    ['A', 'A / Part 2', 'B', 'Talks']);
  assert.deepEqual(names(['Albums/Only/1.mp3']), ['Only']);
  assert.deepEqual(names(['A/1.mp3', 'B/1.mp3']), ['A', 'B']);
});

test('takes a leading number only where most files have one', () => {
  const files = (keys) => scan(keys).found[0].files.map(({ title, number }) => [title, number]);
  assert.deepEqual(files(['A/01 - One.mp3', 'A/02_Two.mp3', 'A/Bonus.mp3']), [['One', 1], ['Two', 2], ['Bonus', undefined]]);
  assert.deepEqual(files(['A/7 Days.mp3', 'A/Morning.mp3', 'A/Night.mp3']), [['7 Days', undefined], ['Morning', undefined], ['Night', undefined]]);
  assert.deepEqual(files(['A/16-03-2019 Talk.mp3', 'A/23-03-2019 Talk.mp3']), [['16-03-2019 Talk', undefined], ['23-03-2019 Talk', undefined]]);
});

test('leaves out what the catalog has, and names what a phone can’t play', () => {
  const result = scan(['Audio/old.mp3', 'A/1.mp3', 'A/2.mp3', 'A/cover.jpg', 'A/back.jpg', 'B/x.wma', 'B/notes.txt', 'loose.mp3', 'A/._1.mp3', 'C/'], {
    episodes: [{ file: 'Audio/old.mp3' }, { file: 'A/1.mp3' }],
    albums: [{ id: 'a', name: 'My name', folder: 'A' }],
  });
  assert.deepEqual(brief(result), [['My name', ['2']]]);
  assert.equal(result.found[0].artwork, 'A/cover.jpg');
  assert.deepEqual([result.unplayable, result.loose], [['B/x.wma'], ['loose.mp3']]);
});

const programs = [{ id: 'jpmak', name: 'JPMAK' }, { id: 'yuva-manch', name: 'Yuva Manch' }];
const folders = { jpmak: 'JPMAK', 'yuva-manch': 'Yuva Manch' };
const object = (key, more) => ({ key, size: 100, etag: key, ...more });

test('a scan for albums passes over the programs’ files', () => {
  const result = scan(['Audio/loose.mp3', 'Audio/yuva-manch/1.mp3', 'Audio/Om/1.mp3', 'Video/JPMAK/a.mp4', 'programs/jpmak/audio/x-1a2b3c4d.mp3',
    'Thumbnails/JPMAK/a.jpg', 'Songs/A/1.mp3'], { folders });
  assert.deepEqual(brief(result), [['A', ['1']], ['Om', ['1']]]);
  assert.equal(result.shows.length, 4);
});

test('plans a new place for everything the app uses, and lists the rest', async () => {
  const objects = [
    object('Audio/16-03-2019 Introduction JPMAK.mp3'), object('Audio/JPMAK/done.mp3'), object('Audio/JPMAK/Same.mp3'),
    object('programs/yuva-manch/audio/2-waves-6c0ba0ec.m4a'), object('programs/yuva-manch/thumbnails/a.jpg'), object('old/Same.mp3'),
    object('Audio/new.mp3'), object('Audio/yuva manch/x.mp3'), object('programs/jpmak/audio/gone-1a2b3c4d.mp3'), object('Songs/1.mp3'), object('v.mp4'), object('notes.txt'),
  ];
  const episode = (file, programId, more) => ({ id: file, file, programId, ...more });
  const catalog = {
    programs, albums: [], folders, episodes: [
      episode('Audio/16-03-2019 Introduction JPMAK.mp3', 'jpmak'), episode('Audio/JPMAK/done.mp3', 'jpmak'), episode('old/Same.mp3', 'jpmak'),
      episode('programs/yuva-manch/audio/2-waves-6c0ba0ec.m4a', 'yuva-manch', { artwork: 'programs/yuva-manch/thumbnails/a.jpg' }),
      episode('v.mp4', 'jpmak'), episode('Songs/1.mp3', 'jpmak', { albumId: 'album-1' }), episode('lost.mp3', 'jpmak'),
    ],
  };
  const plan = await findPlan(objects, catalog);
  const moved = placeMoves(objects, plan.moves, plan.used);
  assert.deepEqual(moved.map(({ from, to }) => [from, to]), [
    ['Audio/16-03-2019 Introduction JPMAK.mp3', 'Audio/JPMAK/16-03-2019 Introduction JPMAK.mp3'],
    ['old/Same.mp3', 'Audio/JPMAK/Same (2).mp3'],
    ['programs/yuva-manch/audio/2-waves-6c0ba0ec.m4a', 'Audio/Yuva Manch/2-waves.m4a'],
    ['programs/yuva-manch/thumbnails/a.jpg', 'Thumbnails/Yuva Manch/a.jpg'],
    ['v.mp4', 'Video/JPMAK/v.mp4'],
  ]);
  assert.deepEqual(plan.missing, ['lost.mp3']);
  assert.deepEqual(plan.strays.map(({ key, programId, removed }) => [key, programId, removed]), [
    ['Audio/JPMAK/Same.mp3', 'jpmak', false], ['Audio/new.mp3', undefined, false], ['Audio/yuva manch/x.mp3', 'yuva-manch', false],
    ['programs/jpmak/audio/gone-1a2b3c4d.mp3', 'jpmak', true],
  ]);
  const [here, there] = placeMoves(objects, [strayMove(plan.strays[0], 'JPMAK'), strayMove(plan.strays[2], 'Yuva Manch')], plan.used);
  assert.deepEqual([here.to, there.to], ['Audio/JPMAK/Same.mp3', 'Audio/Yuva Manch/x.mp3']);
});

test('knows old copies, and goes on after an interruption', async () => {
  // The first 12 letters of the path's SHA-256, as the server writes it.
  const copiedFrom = await crypto.subtle.digest('SHA-256', new TextEncoder().encode('Audio/a.mp3'))
    .then((hash) => Buffer.from(hash).toString('hex').slice(0, 12));
  const objects = [object('Audio/a.mp3', { etag: 'A' }), object('Audio/twin.mp3', { etag: 'A' }),
    object('Audio/JPMAK/a.mp3', { etag: 'A', copyOf: 'A', copiedFrom })];
  const planFor = (file) => findPlan(objects, { programs, albums: [], folders, episodes: [{ id: 'a', programId: 'jpmak', file }] });

  // Copied, but the app doesn't know yet: the copy is used again.
  const before = await planFor('Audio/a.mp3');
  assert.deepEqual(placeMoves(objects, before.moves, before.used).map(({ to }) => to), ['Audio/JPMAK/a.mp3']);
  assert.deepEqual([before.oldCopies, before.strays.map(({ key }) => key)], [[], ['Audio/twin.mp3']]);

  // The same sound under another name was not copied, so it is no old copy.
  const after = await planFor('Audio/JPMAK/a.mp3');
  assert.deepEqual(after.oldCopies.map(({ from, to }) => [from, to]), [['Audio/a.mp3', 'Audio/JPMAK/a.mp3']]);
  assert.deepEqual([after.moves, after.strays.map(({ key }) => key)], [[], ['Audio/twin.mp3']]);
});

test('a date puts a recording in its year, and no date leaves it where it is', async () => {
  const files = ['Audio/JPMAK/a.mp3', 'Audio/JPMAK/b.mp3', 'Audio/JPMAK/2025/c.mp3', 'Audio/JPMAK/2025/d.mp3', 'Audio/JPMAK/2026/e.mp3', 'x/2024/f.mp3'];
  const dates = [{ broadcastAt: '2026-12-01T09:00' }, {}, { date: '2026-01-02' }, {}, { broadcastAt: '2026-05-05' }, {}];
  const objects = files.map((key) => object(key));
  const plan = await findPlan(objects, {
    programs, albums: [], folders, episodes: files.map((file, index) => ({ id: file, file, programId: 'jpmak', ...dates[index] })),
  });
  assert.deepEqual(placeMoves(objects, plan.moves, plan.used).map(({ from, to }) => [from, to]), [
    ['Audio/JPMAK/a.mp3', 'Audio/JPMAK/2026/a.mp3'], ['Audio/JPMAK/2025/c.mp3', 'Audio/JPMAK/2026/c.mp3'], ['x/2024/f.mp3', 'Audio/JPMAK/f.mp3'],
  ]);
  assert.equal(strayMove(object('v.mp4'), 'JPMAK', '2026-12-01').folder, 'Video/JPMAK/2026');
  // A year inside a program's folder is not an album.
  assert.deepEqual(brief(scan(['Audio/JPMAK/2026/new.mp3'], { folders })), []);
});
