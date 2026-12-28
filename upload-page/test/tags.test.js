// The files hold real tags, written with mutagen and ffmpeg.
import assert from 'node:assert/strict';
import { openAsBlob } from 'node:fs';
import { test } from 'node:test';
import { readTags, readWhen } from '../src/tags.client.js';

const read = async (name) => readTags(await openAsBlob(new URL(`files/${name}`, import.meta.url)));
const hindi = { program: 'युवा मंच', title: 'नमस्ते', date: '2019-03-16', time: '09:00', description: 'समानता', guest: 'Dr Mehta', number: 5 };

for (const [name, expected, picture] of [
  ['v23-utf16.mp3', { ...hindi, rj: 'Asha' }, 'image/jpeg'],
  ['v24-utf8.mp3', { ...hindi, rj: 'Asha, Ravi' }, 'image/jpeg'],
  ['v23-latin.mp3', { ...hindi, program: 'JPMAK', rj: 'Asha', title: 'Café', description: 'About fairness\nPart two' }, 'image/png'],
  ['ffmpeg.mp3', { program: 'JPMAK', rj: 'Asha', title: 'By ffmpeg', number: 7, description: 'From ffmpeg' }, undefined],
  ['end.mp4', { ...hindi, number: 12, rj: 'Asha, Ravi' }, 'image/png'],
  ['front.mp4', { ...hindi, number: 12, rj: 'Asha, Ravi' }, 'image/png'],
]) {
  test(`reads the tags of ${name}`, async () => {
    const { picture: found, ...tags } = await read(name);
    assert.deepEqual(tags, expected);
    assert.equal(found?.type, picture);
  });
}

test('a file cut off at any point never fails', async () => {
  for (const name of ['v23-utf16.mp3', 'v24-utf8.mp3', 'end.mp4']) {
    const file = await openAsBlob(new URL(`files/${name}`, import.meta.url));
    for (let size = 0; size < file.size; size += 97) await readTags(file.slice(0, size));
  }
  assert.deepEqual(await readTags(new Blob(['no tags here at all'])), {});
});

test('reads the ways people write a date and time', () => {
  assert.deepEqual(readWhen('16-03-2019 9:00'), { date: '2019-03-16', time: '09:00' });
  assert.deepEqual(readWhen('2019-03-16 21:30:00'), { date: '2019-03-16', time: '21:30' });
  assert.deepEqual(readWhen('16/03/2019'), { date: '2019-03-16' });
  for (const bad of ['2019', '31-02-2019', 'Saturday', '', undefined]) assert.equal(readWhen(bad), null);
});
