import { readTags, realDate } from './tags.js';
import { findAlbums, findPlan, placeMoves, sameProgram, strayMove } from './folders.js';

const $ = (id) => document.getElementById(id);
const state = { programs: [], albums: [], episodes: [], folders: {}, partBytes: 0 };
const PICTURES = ['image/jpeg', 'image/png', 'image/webp'];
// Plenty for a phone, and quick to load in a long list.
const PICTURE_PIXELS = 1000;
const PICTURE_BYTES = 300 * 1024;

// ---------- Helpers

async function api(method, path, body) {
  let response;
  const raw = body instanceof Blob;
  try {
    response = await fetch(path, {
      method,
      headers: body && { 'content-type': raw ? body.type : 'application/json' },
      body: raw ? body : body && JSON.stringify(body),
    });
  } catch {
    // An expired sign-in also ends up here.
    throw new Error('Could not reach the server. Check your internet and try again. If it keeps happening, reload the page and sign in.');
  }
  const answer = await response.json().catch(() => null);
  if (!response.ok || !answer) throw new Error(answer?.error ?? 'Something went wrong. Please try again.');
  return answer;
}

function element(tag, props, ...children) {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children.filter((child) => child != null));
  return node;
}

function say(id, text, kind = '') {
  $(id).textContent = text ?? '';
  $(id).className = `message ${kind}`;
  $(id).hidden = !text;
}

const programOf = (id) => state.programs.find((program) => program.id === id);
const sameText = (a, b) => (a ?? '').trim().toLowerCase() === (b ?? '').trim().toLowerCase();
const count = (number, word) => `${number} ${word}${number === 1 ? '' : 's'}`;
const formatSize = (bytes) => bytes >= 1e9 ? `${(bytes / 1e9).toFixed(2)} GB` : bytes < 1e5 ? `${Math.ceil(bytes / 1000)} KB` : `${(bytes / 1e6).toFixed(1)} MB`;

function formatLength(seconds) {
  const whole = Math.round(seconds);
  const hours = Math.floor(whole / 3600);
  const minutes = String(Math.floor(whole / 60) % 60);
  const rest = String(whole % 60).padStart(2, '0');
  return hours ? `${hours}:${minutes.padStart(2, '0')}:${rest}` : `${minutes}:${rest}`;
}

/** [group, its programs], in the app's order. Programs without one come last. */
function groupedPrograms() {
  const groups = new Map(state.programs.filter(({ group }) => group).map(({ group }) => [group, []]));
  groups.set('', []);
  for (const program of state.programs) groups.get(program.group ?? '').push(program);
  if (!groups.get('').length) groups.delete('');
  return [...groups];
}

const programChoices = () => groupedPrograms().flatMap(([group, programs]) => {
  const options = programs.map(({ id, name }) => new Option(name, id));
  return group ? [element('optgroup', { label: group }, ...options)] : options;
});

function programOptions(select, chosen, unknownName, emptyText = 'Choose a program') {
  select.replaceChildren(
    new Option(emptyText, ''),
    ...programChoices(),
  );
  if (unknownName) select.append(new Option(`Add “${unknownName}” as a new program`, '+new'));
  select.value = chosen ?? '';
  if (select.selectedIndex < 0) select.value = '';
}

/** Runs `work` with the button off, and shows what went wrong if it fails. */
async function withButton(button, messageId, work) {
  if (button.disabled) return;
  button.disabled = true;
  say(messageId);
  try { await work(); } catch (error) { say(messageId, error.message, 'error'); } finally { button.disabled = false; }
}

/** The picture as the app needs it: a large one is made smaller. */
async function preparePicture(file) {
  const image = await createImageBitmap(file).catch(() => null);
  if (!image) throw new Error('This picture could not be read. Choose a JPG or PNG.');
  const scale = Math.min(1, PICTURE_PIXELS / Math.max(image.width, image.height));
  if (scale === 1 && file.size <= PICTURE_BYTES && PICTURES.includes(file.type)) return file;
  const canvas = element('canvas', { width: Math.round(image.width * scale), height: Math.round(image.height * scale) });
  const context = canvas.getContext('2d');
  context.fillStyle = '#fff';
  context.fillRect(0, 0, canvas.width, canvas.height);
  context.drawImage(image, 0, 0, canvas.width, canvas.height);
  return new Promise((done) => canvas.toBlob(done, 'image/jpeg', 0.85));
}

const sendArtwork = async (picture, programId) =>
  (await api('POST', `/api/artwork?${new URLSearchParams(programId && { program: programId })}`, picture)).key;

async function loadState() {
  Object.assign(state, await api('GET', '/api/state'));
  showAll();
}

function showAll() {
  showPrograms();
  showRecordings();
  showAlbums();
  for (const row of rows) updateRow(row);
}

// ---------- Upload: reading the files

const rows = [];
let busy = false;
let stopped = false;
let currentRequest = null;

/** Finds the date, program and title in "16-03-2019 Introduction JPMAK.mp3". */
function readFileName(fileName) {
  let rest = fileName.replace(/\.[^.]+$/, '').replace(/_/g, ' ');
  const found = {};
  const day = rest.match(/(?<!\d)(?:(\d{1,2})[-. ](\d{1,2})[-. ](\d{4})|(\d{4})[-. ](\d{1,2})[-. ](\d{1,2}))(?!\d)/);
  if (day) {
    found.date = realDate(day[3] ?? day[4], day[2] ?? day[5], day[1] ?? day[6]);
    if (found.date) rest = rest.replace(day[0], ' ');
  }
  // Longest first, so "Yuva Manch Special" wins over "Yuva Manch".
  for (const { id, name } of [...state.programs].sort((a, b) => b.name.length - a.name.length)) {
    const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const whole = new RegExp(`(?<![\\p{L}\\p{M}\\p{N}])${escaped}(?![\\p{L}\\p{M}\\p{N}])`, 'iu');
    if (whole.test(rest)) {
      found.programId = id;
      rest = rest.replace(whole, ' ');
      break;
    }
  }
  found.title = rest.replace(/\s+/g, ' ').replace(/^[\s\-–,]+|[\s\-–,]+$/g, '');
  return found;
}

/** The length of a chosen file, or of one at an address. */
function readDuration(source, isVideo) {
  return new Promise((done) => {
    const player = document.createElement(isVideo ? 'video' : 'audio');
    const address = source instanceof Blob ? URL.createObjectURL(source) : source;
    const finish = (seconds) => {
      clearTimeout(timer);
      player.onloadedmetadata = player.onerror = null;
      player.removeAttribute('src');
      URL.revokeObjectURL(address);
      done(Number.isFinite(seconds) && seconds > 0 ? seconds : null);
    };
    const timer = setTimeout(() => finish(null), 20000);
    player.preload = 'metadata';
    player.onloadedmetadata = () => finish(player.duration);
    player.onerror = () => finish(null);
    player.src = address;
  });
}

async function addFiles(files) {
  if (busy) return;
  say('upload-message');
  for (const row of rows.filter(({ status }) => status === 'done')) removeRow(row);
  const refused = [];
  const added = [];
  for (const file of files) {
    if (!/\.(mp3|m4a|aac|wav|mp4|m4v|mov)$/i.test(file.name)) {
      refused.push(file.name);
    } else if (!rows.some((row) => row.file.name === file.name && row.file.size === file.size)) {
      added.push(addRow(file));
    }
  }
  if (refused.length) {
    say('upload-message', `Left out, because they are not MP3 or MP4 (or M4A, AAC, WAV, M4V, MOV): ${refused.join(', ')}`, 'error');
  }
  updateActions();
  // A few at a time, so many large files don't slow the browser down.
  const queue = [...added];
  await Promise.all(Array.from({ length: 4 }, async () => {
    for (let row = queue.shift(); row; row = queue.shift()) await readRow(row);
  }));
}

async function readRow(row) {
  const [tags, duration] = await Promise.all([readTags(row.file), readDuration(row.file, row.isVideo)]);
  const named = readFileName(row.file.name);
  row.duration = duration;
  row.tags = tags;
  if (tags.picture) setPicture(row, await preparePicture(tags.picture).catch(() => null));
  const tagged = state.programs.find(({ name }) => sameProgram(name, tags.program));
  row.unknownProgram = tags.program && !tagged ? tags.program : null;
  const { programId, number, title, date, guest, description } = row.inputs;
  programOptions(programId, tags.program ? tagged?.id : named.programId, row.unknownProgram);
  number.value = tags.number ?? '';
  title.value = (tags.title ?? named.title).slice(0, 200);
  date.value = tags.date ?? named.date ?? '';
  guest.value = (tags.guest ?? '').slice(0, 200);
  description.value = (tags.description ?? '').slice(0, 2000);
  row.status = 'waiting';
  updateRow(row);
}

/** The program decides the RJ and time. The tags count only if it has none. */
function fixedOf({ inputs, tags }) {
  const program = programOf(inputs.programId.value);
  return {
    rj: program?.rj ?? tags.rj ?? '',
    time: program?.broadcastTime ?? tags.time ?? '',
  };
}

function setPicture(row, picture) {
  if (row.pictureAddress) URL.revokeObjectURL(row.pictureAddress);
  row.picture = picture;
  row.pictureAddress = picture && URL.createObjectURL(picture);
  row.artwork = null; // not sent yet
}

// ---------- Upload: the table

function addRow(file) {
  const isVideo = /\.(mp4|m4v|mov)$/i.test(file.name);
  const inputs = {
    programId: element('select'),
    number: element('input', { type: 'number', min: 1, step: 1 }),
    title: element('input', { maxLength: 200 }),
    date: element('input', { type: 'date' }),
    guest: element('input', { maxLength: 200 }),
    description: element('textarea', { maxLength: 2000 }),
  };
  const labels = {
    programId: 'Program', number: 'Episode number', title: 'Title', date: 'Broadcast date',
    guest: 'Guest (optional)', description: 'Description (optional)',
  };
  const row = {
    file, isVideo, inputs, status: 'reading', duration: null, tags: {}, unknownProgram: null,
    picture: null, pictureAddress: null, artwork: null, key: null, anyway: false,
  };
  row.fixed = element('div', { className: 'hint' });
  const pictureInput = element('input', { type: 'file', accept: 'image/*', hidden: true });
  pictureInput.addEventListener('change', async () => {
    try {
      setPicture(row, await preparePicture(pictureInput.files[0]));
    } catch (error) {
      say('upload-message', error.message, 'error');
    }
    pictureInput.value = '';
    updateRow(row);
  });
  row.thumb = element('button', { type: 'button', className: 'thumb', onclick: () => pictureInput.click() });
  row.thumb.setAttribute('aria-label', `Choose a thumbnail for ${file.name}`);
  row.facts = element('div', { className: 'hint' });
  row.note = element('div', { className: 'status' });
  row.bar = element('progress', { max: 1, value: 0, hidden: true });
  row.bar.setAttribute('aria-label', `Upload of ${file.name}`);
  row.remove = element('button', { type: 'button', className: 'close', textContent: '×', onclick: () => { removeRow(row); updateActions(); } });
  row.remove.setAttribute('aria-label', `Take ${file.name} out of the table`);
  row.node = element('tr', {},
    element('td', {}, element('div', { className: 'file' }, row.thumb, pictureInput, element('div', {},
      element('div', { className: 'file-name', textContent: file.name }), row.facts, row.note, row.bar))),
    ...Object.entries(inputs).map(([name, input]) => {
      input.setAttribute('aria-label', `${labels[name]} for ${file.name}`);
      input.addEventListener('input', () => updateRow(row));
      const cell = element('td', {}, input, name === 'programId' ? row.fixed : null);
      cell.dataset.label = labels[name];
      return cell;
    }),
    element('td', {}, row.remove));
  programOptions(inputs.programId, '');
  inputs.programId.addEventListener('change', () => chooseProgram(row));
  $('rows').tBodies[0].append(row.node);
  rows.push(row);
  updateRow(row);
  return row;
}

function removeRow(row) {
  rows.splice(rows.indexOf(row), 1);
  setPicture(row, null);
  row.node.remove();
}

async function chooseProgram(row) {
  if (row.inputs.programId.value === '+new') {
    const name = row.unknownProgram;
    row.inputs.programId.disabled = true;
    try {
      const program = await api('POST', '/api/programs', {
        form: { name, rj: row.tags.rj, broadcastTime: row.tags.time },
      });
      state.programs.push(program);
      say('upload-message', `“${name}” is added${program.rj ? ` with RJ ${program.rj}` : ''}. Check its RJ, time and thumbnail under Programs.`, 'done');
      for (const other of rows.filter(({ unknownProgram }) => sameText(unknownProgram, name))) {
        other.unknownProgram = null;
        programOptions(other.inputs.programId, program.id);
      }
      showPrograms();
    } catch (error) {
      row.inputs.programId.value = '';
      say('upload-message', error.message, 'error');
    }
  }
  for (const other of rows) updateRow(other);
}

/** What a row still needs, as [input name, words]. */
function missingIn({ inputs }) {
  const { programId, number, title, date } = inputs;
  const missing = [];
  if (!programId.value || programId.value === '+new') missing.push(['programId', 'program']);
  if (!title.value.trim()) missing.push(['title', 'title']);
  if (!number.checkValidity()) missing.push(['number', 'a whole number']);
  else if (!date.value && !number.value) missing.push(['date', 'broadcast date or number']);
  return missing;
}

/** True if another recording of the program already has this number. */
function numberTaken(row) {
  const { programId, number } = row.inputs;
  if (!number.value) return false;
  return state.episodes.some((episode) => episode?.programId === programId.value && episode.number === Number(number.value))
    || rows.some((other) => other !== row && other.status !== 'done'
      && other.inputs.programId.value === programId.value && other.inputs.number.value === number.value);
}

function looksUploaded(row) {
  const { programId, title, date } = row.inputs;
  return state.episodes.some((episode) => episode?.sizeBytes === row.file.size
    && (sameText(episode.title, title.value)
      || (episode.programId === programId.value && String(episode.broadcastAt ?? episode.date).startsWith(date.value || '-'))));
}

/** Waiting rows that "Upload all" would send now. */
const readyRows = () => rows.filter((row) =>
  ['waiting', 'failed'].includes(row.status) && !missingIn(row).length && (row.anyway || !looksUploaded(row)));

function updateRow(row) {
  const { status, inputs, note } = row;
  const editable = ['waiting', 'failed'].includes(status) && !busy;
  if (editable && document.activeElement !== inputs.programId) {
    programOptions(inputs.programId, inputs.programId.value, row.unknownProgram);
  }
  const missing = editable ? missingIn(row) : [];
  for (const [name, input] of Object.entries(inputs)) {
    input.disabled = !editable;
    input.setAttribute('aria-invalid', missing.some(([field]) => field === name));
  }
  row.remove.disabled = busy;
  row.thumb.disabled = !editable;
  const program = programOf(inputs.programId.value);
  const picture = row.pictureAddress ?? (program?.artwork ? pictureAddress(program.artwork) : null);
  if (row.shownPicture !== picture) {
    row.thumb.replaceChildren(picture ? element('img', { src: picture, alt: '' }) : 'Add picture');
    row.shownPicture = picture;
  }
  const { rj, time } = fixedOf(row);
  row.fixed.textContent = program ? [
    rj ? `RJ ${rj}` : 'No RJ', time,
    row.tags.rj && !sameText(row.tags.rj, rj) && `the tag says ${row.tags.rj}`,
  ].filter(Boolean).join(', ') : '';
  row.facts.textContent = [
    row.isVideo ? 'Video' : 'Audio',
    status === 'reading' ? null : row.duration ? formatLength(row.duration) : 'length not found',
    formatSize(row.file.size),
  ].filter(Boolean).join(', ');
  row.bar.hidden = status !== 'uploading';
  note.className = 'status';
  if (status === 'reading') note.textContent = 'Reading the tags…';
  else if (status === 'uploading') note.textContent = 'Uploading…';
  else if (status === 'done') {
    note.textContent = '✓ Uploaded';
    note.classList.add('done');
  } else if (missing.length) {
    note.classList.add('needs');
    note.textContent = row.unknownProgram && !inputs.programId.value
      ? `“${row.unknownProgram}” is not in your programs. ` : '';
    note.append(`Needs: ${missing.map(([, word]) => word).join(', ')}`);
  } else if (status === 'failed') {
    note.classList.add('failed');
    note.textContent = row.error;
  } else if (!row.anyway && looksUploaded(row)) {
    note.replaceChildren('Looks already uploaded, so it will be skipped. ', element('button', {
      type: 'button', className: 'link', textContent: 'Upload anyway',
      onclick: () => { row.anyway = true; updateRow(row); },
    }));
  } else note.textContent = numberTaken(row) ? `Ready. Number ${inputs.number.value} is used more than once in this program.` : 'Ready';
  updateActions();
}

function updateActions() {
  $('rows').hidden = $('upload-actions').hidden = !rows.length;
  const ready = busy ? 0 : readyRows().length;
  $('upload-all').disabled = !ready || rows.some(({ status }) => status === 'reading');
  if (!busy) $('upload-all').textContent = ready ? `Upload ${count(ready, 'recording')}` : 'Upload all';
  $('files').disabled = $('clear').disabled = busy;
  $('stop').hidden = $('keep-open').hidden = !busy;
}

// ---------- Upload: sending

function sendPart(address, blob, onProgress) {
  return new Promise((done, fail) => {
    const request = new XMLHttpRequest();
    currentRequest = request;
    request.open('PUT', address);
    request.upload.onprogress = (event) => onProgress(event.loaded);
    request.onload = () => {
      let answer = null;
      try { answer = JSON.parse(request.responseText); } catch { /* handled below */ }
      if (request.status === 200 && answer?.etag) done(answer);
      else fail(new Error(answer?.error ?? 'Something went wrong while uploading.'));
    };
    request.onerror = () => fail(new Error('The connection was lost. Press Upload to try again.'));
    request.onabort = () => fail(new Error('Stopped.'));
    request.send(blob);
  });
}

async function sendFile(file, { programId, date }, onProgress) {
  const { key, uploadId, token } = await api('POST', '/api/uploads', { fileName: file.name, size: file.size, programId, date });
  try {
    const parts = [];
    for (let start = 0; start < file.size; start += state.partBytes) {
      const blob = file.slice(start, start + state.partBytes);
      const address = `/api/uploads/part?${new URLSearchParams({ key, uploadId, part: parts.length + 1 })}`;
      for (let attempt = 1; ; attempt++) {
        if (stopped) throw new Error('Stopped.');
        try {
          const part = await sendPart(address, blob, (loaded) => onProgress((start + Math.min(loaded, blob.size)) / file.size));
          parts.push({ partNumber: part.partNumber, etag: part.etag });
          break;
        } catch (error) {
          if (stopped || attempt === 4) throw error;
          await new Promise((next) => setTimeout(next, 1500 * attempt));
        }
      }
    }
    const complete = () => api('POST', '/api/uploads/complete', { key, uploadId, token, parts, size: file.size });
    await complete().catch(complete);
    return key;
  } catch (error) {
    api('POST', '/api/uploads/cancel', { key, uploadId }).catch(() => {});
    throw error;
  }
}

async function uploadRow(row) {
  const form = {
    ...Object.fromEntries(Object.entries(row.inputs).map(([name, input]) => [name, input.value])),
    ...fixedOf(row),
  };
  row.status = 'uploading';
  row.bar.value = 0;
  updateRow(row);
  try {
    // After a failure, only what is still missing is sent again.
    if (row.picture) form.artwork = row.artwork ??= await sendArtwork(row.picture, form.programId);
    row.key ??= await sendFile(row.file, form, (part) => {
      row.bar.value = part;
      row.note.textContent = `Uploading… ${Math.floor(part * 100)}%`;
    });
    const save = () => api('POST', '/api/episodes', { file: row.key, durationSeconds: row.duration, form });
    state.episodes.unshift(await save().catch(save));
    row.status = 'done';
  } catch (error) {
    row.status = 'failed';
    row.error = error.message;
  }
}

async function uploadAll() {
  const queue = readyRows();
  if (busy || !queue.length) return;
  busy = true;
  stopped = false;
  say('upload-message');
  for (const row of rows) updateRow(row);
  for (const [index, row] of queue.entries()) {
    if (stopped) break;
    $('upload-all').textContent = `Uploading ${index + 1} of ${queue.length}…`;
    await uploadRow(row);
    updateRow(row);
  }
  busy = false;
  currentRequest = null;
  const done = queue.filter(({ status }) => status === 'done');
  const failed = queue.filter(({ status }) => status === 'failed').length;
  const left = rows.filter(({ status }) => status !== 'done').length - failed;
  say('upload-message', [
    done.length && `${count(done.length, 'recording')} uploaded. The app shows ${done.length === 1 ? 'it' : 'them'} the next time it loads its list.`,
    failed && (stopped ? 'Stopped. Press Upload to go on.' : `${count(failed, 'recording')} failed. Press Upload to try again.`),
    left && `${count(left, 'recording')} not uploaded yet.`,
  ].filter(Boolean).join(' '), failed && !stopped ? 'error' : done.length ? 'done' : '');
  showAll();
}

$('files').addEventListener('change', (event) => {
  const files = [...event.target.files];
  event.target.value = '';
  addFiles(files);
});
for (const name of ['dragover', 'dragleave', 'drop']) {
  $('drop').addEventListener(name, (event) => {
    event.preventDefault();
    $('drop').classList.toggle('over', name === 'dragover' && !busy);
    if (name === 'drop') addFiles([...event.dataTransfer.files]);
  });
}
$('upload-all').addEventListener('click', uploadAll);
$('stop').addEventListener('click', () => { stopped = true; currentRequest?.abort(); });
$('clear').addEventListener('click', () => {
  for (const row of [...rows]) removeRow(row);
  say('upload-message');
  updateActions();
});
addEventListener('beforeunload', (event) => { if (busy || organizing) event.preventDefault(); });

// ---------- Recordings

function itemRow({ title, facts, cover, actions }) {
  const buttons = Object.entries(actions).map(([name, onclick]) => {
    const button = element('button', { type: 'button', textContent: name, onclick });
    button.setAttribute('aria-label', `${name} ${title}`);
    return button;
  });
  return element('div', { className: 'item' }, cover,
    element('div', {}, element('h3', { textContent: title }), element('p', { className: 'hint', textContent: facts.filter(Boolean).join(' · ') })),
    element('div', { className: 'actions' }, ...buttons));
}

const MOST_SHOWN = 300;
const albumOf = (id) => state.albums.find((album) => album.id === id);
const whenOf = (episode) => String(episode.broadcastAt ?? episode.date ?? '');

function showRecordings() {
  const chosen = $('filter').value;
  $('filter').replaceChildren(new Option('All recordings', ''), ...programChoices(),
    ...(state.albums.length ? [element('optgroup', { label: 'Albums' }, ...state.albums.map(({ id, name }) => new Option(name, id)))] : []));
  $('filter').value = programOf(chosen) || albumOf(chosen) ? chosen : '';
  const shown = state.episodes
    .filter((episode) => episode && (!$('filter').value || [episode.programId, episode.albumId].includes($('filter').value)))
    .sort(albumOf($('filter').value)
      ? (a, b) => (a.number ?? Infinity) - (b.number ?? Infinity) || 0
      : (a, b) => whenOf(b).localeCompare(whenOf(a)));
  $('recordings').replaceChildren(...shown.slice(0, MOST_SHOWN).map((episode) => {
    const program = programOf(episode.programId);
    return itemRow({
      title: episode.title,
      facts: [
        episode.kind === 'video' ? 'Video' : 'Audio', program?.name, albumOf(episode.albumId)?.name, episode.number && `No. ${episode.number}`,
        episode.rj ?? program?.rj, episode.guest && `Guest: ${episode.guest}`,
        whenOf(episode).replace('T', ', '), episode.durationSeconds && formatLength(episode.durationSeconds),
      ],
      actions: { Edit: () => openEpisode(episode), Remove: () => openRemove(episode.title,
        'It will leave the app’s list. The file itself stays in your R2 bucket.',
        `/api/episodes/${encodeURIComponent(episode.id)}`, 'recordings-message') },
    });
  }));
  if (shown.length > MOST_SHOWN) {
    $('recordings').append(element('p', { textContent: `Showing ${MOST_SHOWN} of ${shown.length}. Choose a program or album above to see the others.` }));
  }
  if (!shown.length) $('recordings').append(element('p', { textContent: 'No recordings here yet.' }));
}
$('filter').addEventListener('change', showRecordings);

let editing = null;
const episodeInputs = $('episode-form').elements;
episodeInputs.rj.addEventListener('input', () => { episodeInputs.rj.dataset.own = 'yes'; });
episodeInputs.programId.addEventListener('change', () => showProgramRj());

/** The program's RJ, unless this recording has its own. */
function showProgramRj() {
  if (!episodeInputs.rj.dataset.own) episodeInputs.rj.value = programOf(episodeInputs.programId.value)?.rj ?? '';
}

function openEpisode(episode) {
  editing = episode;
  $('episode-form').reset();
  say('episode-message');
  programOptions(episodeInputs.programId, episode.programId, null, episode.albumId ? 'No program, only the album' : undefined);
  const [date, time = ''] = whenOf(episode).split('T');
  const values = { title: episode.title, number: episode.number, guest: episode.guest, rj: episode.rj, date, time: time.slice(0, 5), description: episode.description };
  for (const [name, value] of Object.entries(values)) episodeInputs[name].value = value ?? '';
  episodeInputs.rj.dataset.own = episode.rj ? 'yes' : '';
  showProgramRj();
  // As the app reads it: only a missing field or true means yes.
  episodeInputs.downloadable.checked = episode.downloadable == null || episode.downloadable === true;
  $('episode-picture-hint').textContent = episode.artwork
    ? 'This recording has one. Choose a picture only to replace it.' : `Without one, the app shows the ${episode.programId ? 'program' : 'album'}’s thumbnail.`;
  $('episode-dialog').showModal();
}

$('episode-form').addEventListener('submit', (event) => {
  event.preventDefault();
  withButton(event.target.querySelector('.primary'), 'episode-message', async () => {
    const { programId, title, number, guest, rj, date, time, description, picture, downloadable } = episodeInputs;
    if (!programId.value && !editing.albumId) throw new Error('Choose a program.');
    if (!title.value.trim()) throw new Error('Enter a title.');
    if (!number.checkValidity()) throw new Error('The episode number must be a whole number, such as 12.');
    const [file] = picture.files;
    const artwork = file ? await sendArtwork(await preparePicture(file), programId.value) : editing.artwork;
    await api('PUT', `/api/episodes/${encodeURIComponent(editing.id)}`, {
      form: {
        programId: programId.value, title: title.value, number: number.value, guest: guest.value, rj: rj.value, date: date.value, time: time.value,
        description: description.value, album: editing.album, downloadable: downloadable.checked, artwork,
      },
    });
    $('episode-dialog').close();
    say('recordings-message', `“${title.value.trim()}” is saved.`, 'done');
    await loadState();
  });
});

// ---------- Programs

const pictureAddress = (key) => `/api/picture?${new URLSearchParams({ key })}`;

function showPrograms() {
  const groups = groupedPrograms();
  $('programs').replaceChildren(...groups.flatMap(([group, programs]) => [
    element('h2', { textContent: group || 'More programs', hidden: !group && groups.length === 1 }),
    ...programs.map(programRow),
  ]));
  $('groups').replaceChildren(...groups.filter(([group]) => group).map(([group]) => new Option(group)));
  if (!state.programs.length) $('programs').append(element('p', { textContent: 'No programs yet. Add the first one.' }));
}

function programRow(program) {
  const recordings = state.episodes.filter((episode) => episode?.programId === program.id).length;
  return itemRow({
    title: program.name,
    facts: [program.rj ?? 'No RJ yet', program.broadcastTime ?? 'no time yet', count(recordings, 'recording')],
    cover: program.artwork
      ? element('img', { className: 'cover', src: pictureAddress(program.artwork), alt: '' })
      : element('div', { className: 'cover', textContent: Array.from(program.name)[0] }),
    actions: {
      Edit: () => openProgram(program),
      ...(!recordings && { Remove: () => openRemove(program.name, 'The program will leave the app.',
        `/api/programs/${encodeURIComponent(program.id)}`, 'programs-message') }),
    },
  });
}

let editingProgram = null;
const programInputs = $('program-form').elements;

function openProgram(program) {
  editingProgram = program;
  $('program-form').reset();
  say('program-message');
  $('program-heading').textContent = program ? 'Edit program' : 'Add a program';
  // By name: a form's own "name" is something else.
  for (const name of ['name', 'group', 'rj', 'broadcastTime', 'description']) {
    programInputs.namedItem(name).value = program?.[name] ?? '';
  }
  $('program-dialog').showModal();
}
$('add-program').addEventListener('click', () => openProgram(null));

$('program-form').addEventListener('submit', (event) => {
  event.preventDefault();
  withButton(event.target.querySelector('.primary'), 'program-message', async () => {
    const [file] = programInputs.namedItem('picture').files;
    const cover = file && await preparePicture(file);
    const form = Object.fromEntries(['name', 'group', 'rj', 'broadcastTime', 'description']
      .map((name) => [name, programInputs.namedItem(name).value]));
    // If only the thumbnail fails, saving again must not add it twice.
    editingProgram = editingProgram
      ? await api('PUT', `/api/programs/${encodeURIComponent(editingProgram.id)}`, { form })
      : await api('POST', '/api/programs', { form });
    if (cover) await api('PUT', `/api/programs/${encodeURIComponent(editingProgram.id)}/cover`, cover);
    $('program-dialog').close();
    say('programs-message', `“${editingProgram.name}” is saved.`, 'done');
    await loadState();
  });
});

// ---------- Albums

const UNREADABLE = new Set(); // lengths that could not be read, until a reload
let found = [];
let readingLengths = false;

function showAlbums() {
  const sizes = new Map();
  for (const episode of state.episodes) sizes.set(episode?.albumId, (sizes.get(episode?.albumId) ?? 0) + 1);
  $('albums').replaceChildren(
    ...(state.albums.length ? [element('h2', { textContent: `In the app (${state.albums.length})` })] : []),
    ...state.albums.map((album) => itemRow({
      title: album.name,
      facts: [count(sizes.get(album.id) ?? 0, 'file'), album.folder && `Folder: ${album.folder}`],
      cover: album.artwork
        ? element('img', { className: 'cover', src: pictureAddress(album.artwork), alt: '', loading: 'lazy' })
        : element('div', { className: 'cover', textContent: Array.from(album.name)[0] }),
      actions: {
        Edit: () => openAlbum(album),
        Remove: () => openRemove(album.name, 'The album will leave the app. Its files stay in your R2 bucket.',
          `/api/albums/${encodeURIComponent(album.id)}`, 'albums-message'),
      },
    })),
  );
  showLengthsButton();
}

$('scan').addEventListener('click', () => withButton($('scan'), 'albums-message', async () => {
  const all = await listBucket('albums-message');
  const { oldCopies } = await findPlan(all, state);
  const scan = findAlbums(all, state, new Set(oldCopies.map(({ from }) => from)));
  found = scan.found;
  showFound();
  const files = found.reduce((sum, album) => sum + album.files.length, 0);
  say('albums-message', [
    found.length ? `Found ${count(files, 'new file')} in ${count(found.length, 'folder')}.` : 'Nothing new. Every folder is already in the app.',
    scan.shows.length && `${count(scan.shows.length, 'file')} in Audio or Video that the app doesn’t have: add ${scan.shows.length === 1 ? 'it' : 'them'} to a program on the Organize tab.`,
    scan.loose.length && `Left out, because they are in no folder: ${listOf(scan.loose)}.`,
    scan.unplayable.length && `Left out, because phones can’t play them: ${listOf(scan.unplayable)}.`,
  ].filter(Boolean).join(' '));
}));

function showFound() {
  $('found').hidden = !found.length;
  $('found-list').replaceChildren(...found.map((album) => {
    album.tick = element('input', { type: 'checkbox', checked: true, onchange: showTicked });
    album.tick.setAttribute('aria-label', `Add ${album.name}`);
    album.input = element('input', { value: album.name, maxLength: 200, disabled: Boolean(album.album) });
    album.input.setAttribute('aria-label', `Album name for ${album.folder}`);
    return element('div', { className: 'found' }, album.tick, album.input,
      element('p', { className: 'hint', textContent: `${count(album.files.length, 'new file')}${album.album ? ' for this album' : ''}. Folder: ${album.folder}` }),
      element('details', {}, element('summary', { textContent: 'Show the files' }),
        element('ol', {}, ...album.files.slice(0, 200).map(({ title, number }) => element('li', { textContent: title, value: number ?? undefined })),
          album.files.length > 200 ? element('p', { textContent: `and ${album.files.length - 200} more` }) : null)));
  }));
  showTicked();
}

function showTicked() {
  const ticked = found.filter(({ tick }) => tick.checked).length;
  $('add-albums').disabled = !ticked;
  $('add-albums').textContent = ticked ? `Add ${count(ticked, 'album')} to the app` : 'Add to the app';
  $('untick').textContent = ticked ? 'Untick all' : 'Tick all';
}
$('untick').addEventListener('click', () => {
  const tick = !found.some((album) => album.tick.checked);
  for (const album of found) album.tick.checked = tick;
  showTicked();
});

$('add-albums').addEventListener('click', async () => {
  let added = false;
  await withButton($('add-albums'), 'albums-message', async () => {
    const chosen = found.filter(({ tick }) => tick.checked);
    if (chosen.some(({ input }) => !input.value.trim())) throw new Error('Every album needs a name.');
    // In parts, so one request never carries too much.
    const parts = [[]];
    let size = 0;
    for (const { folder, input, artwork, files } of chosen) {
      for (let start = 0; start < files.length; start += 400) {
        const some = files.slice(start, start + 400);
        if (size && size + some.length > 400) {
          parts.push([]);
          size = 0;
        }
        parts.at(-1).push({ folder, name: input.value, artwork, files: some });
        size += some.length;
      }
    }
    for (const [index, albums] of parts.entries()) {
      if (parts.length > 1) say('albums-message', `Adding… part ${index + 1} of ${parts.length}`);
      await api('POST', '/api/albums', { albums });
    }
    found = [];
    showFound();
    await loadState();
    say('albums-message', `${count(chosen.length, 'album')} added. The app shows them the next time it loads its list.`, 'done');
    added = true;
  });
  if (added) readLengths();
});

// Lengths and covers come from inside the files, which takes longer, so the
// albums are in the app before this starts.

const withoutLength = () => state.episodes.filter((episode) => episode?.albumId && !episode.durationSeconds && !UNREADABLE.has(episode.id));

function showLengthsButton() {
  const missing = withoutLength().length;
  $('read-lengths').hidden = readingLengths || !missing;
  $('read-lengths').textContent = `Read ${count(missing, 'missing length')}`;
  $('stop-lengths').hidden = !readingLengths;
}

const mediaAddress = (key) => `/api/media?${new URLSearchParams({ key })}`;

/** Looks like a chosen file to readTags, but fetches only the parts it asks for. */
const bucketFile = ({ file, sizeBytes }) => ({
  size: sizeBytes,
  slice: (start, end) => ({
    async arrayBuffer() {
      if (start >= Math.min(end, sizeBytes)) return new ArrayBuffer(0);
      const response = await fetch(mediaAddress(file), { headers: { range: `bytes=${start}-${Math.min(end, sizeBytes) - 1}` } });
      if (response.status !== 206) throw new Error(`Could not read ${file}`);
      return response.arrayBuffer();
    },
  }),
});

async function findCover(album) {
  const files = state.episodes.filter((episode) => episode?.albumId === album.id && episode.sizeBytes);
  for (const episode of files.slice(0, 3)) {
    const { picture } = await readTags(bucketFile(episode));
    if (picture) {
      const saved = await api('PUT', `/api/albums/${encodeURIComponent(album.id)}/cover`, await preparePicture(picture));
      Object.assign(album, saved);
      return;
    }
  }
}

async function readLengths() {
  if (readingLengths) return;
  readingLengths = true;
  showLengthsButton();
  const waiting = withoutLength();
  const queue = [...waiting];
  const total = queue.length;
  let done = 0;
  let lengths = {};
  let problem = null;
  const save = async () => {
    const batch = lengths;
    lengths = {};
    if (!Object.keys(batch).length) return;
    await api('POST', '/api/lengths', { lengths: batch });
    for (const episode of state.episodes) if (batch[episode?.id]) episode.durationSeconds = Math.round(batch[episode.id]);
  };
  try {
    for (const album of state.albums.filter(({ id, artwork }) => !artwork && waiting.some((episode) => episode.albumId === id))) {
      if (!readingLengths) break;
      say('albums-message', `Looking for a cover picture for “${album.name}”…`);
      await findCover(album).catch(() => {}); // an album can do without
    }
    while (queue.length && readingLengths) {
      // Saved every 100 files, so stopping loses little.
      const batch = queue.splice(0, 100);
      await Promise.all(Array.from({ length: 4 }, async () => {
        for (let episode = batch.shift(); episode && readingLengths; episode = batch.shift()) {
          const seconds = await readDuration(mediaAddress(episode.file), episode.kind === 'video');
          if (seconds >= 1) lengths[episode.id] = seconds;
          else UNREADABLE.add(episode.id);
          done++;
          say('albums-message', `The albums are in the app. Reading lengths… ${done} of ${total}. You can stop and go on later.`);
        }
      }));
      await save();
    }
  } catch (error) {
    problem = error;
  }
  const stopped = !readingLengths;
  readingLengths = false;
  showAlbums();
  showRecordings();
  const failed = waiting.filter(({ id }) => UNREADABLE.has(id)).length;
  if (problem) say('albums-message', problem.message, 'error');
  else if (stopped) say('albums-message', `Stopped after ${done} of ${total}. The albums are in the app, and the lengths can be read later.`);
  else say('albums-message', `Done. ${count(state.albums.length, 'album')} in the app.${failed ? ` The length of ${count(failed, 'file')} could not be read, so check that they play.` : ''}`, 'done');
}
$('read-lengths').addEventListener('click', readLengths);
$('stop-lengths').addEventListener('click', () => { readingLengths = false; });

let editingAlbum = null;
const albumInputs = $('album-form').elements;
function openAlbum(album) {
  editingAlbum = album;
  $('album-form').reset();
  say('album-message');
  for (const name of ['name', 'description']) albumInputs.namedItem(name).value = album[name] ?? '';
  $('album-dialog').showModal();
}
$('album-form').addEventListener('submit', (event) => {
  event.preventDefault();
  withButton(event.target.querySelector('.primary'), 'album-message', async () => {
    const address = `/api/albums/${encodeURIComponent(editingAlbum.id)}`;
    const [file] = albumInputs.namedItem('picture').files;
    const cover = file && await preparePicture(file);
    const form = Object.fromEntries(['name', 'description'].map((name) => [name, albumInputs.namedItem(name).value]));
    await api('PUT', address, { form });
    if (cover) await api('PUT', `${address}/cover`, cover);
    $('album-dialog').close();
    say('albums-message', `“${form.name.trim()}” is saved.`, 'done');
    await loadState();
  });
});

// ---------- Organize

const FREE_BYTES = 10e9; // R2 stores this much without a charge
let objects = []; // the bucket at the last check
let plan = null;
let organizing = false;

async function listBucket(messageId) {
  const all = [];
  let cursor = '';
  do {
    const page = await api('GET', `/api/files?${new URLSearchParams({ cursor })}`);
    all.push(...page.files);
    cursor = page.cursor;
    say(messageId, `Looking through the bucket… ${count(all.length, 'file')} so far.`);
  } while (cursor);
  await loadState();
  return all;
}

const listOf = (keys) => `${keys.slice(0, 5).join(', ')}${keys.length > 5 ? ` and ${keys.length - 5} more` : ''}`;
const totalSize = (files) => files.reduce((sum, { size }) => sum + size, 0);

/** Stops early if the person presses Stop. */
async function eachOf(items, atOnce, work) {
  const queue = [...items];
  await Promise.all(Array.from({ length: atOnce }, async () => {
    for (let item = queue.shift(); item && !stopOrganizing; item = queue.shift()) await work(item);
  }));
}

let stopOrganizing = false;
async function whileOrganizing(work) {
  if (organizing) return;
  organizing = true;
  stopOrganizing = false;
  say('organize-message');
  showPlanButtons();
  try {
    await work();
  } catch (error) {
    say('organize-message', error.message, 'error');
  } finally {
    organizing = false;
    showPlanButtons();
  }
}

async function checkBucket() {
  objects = await listBucket('organize-message');
  plan = await findPlan(objects, state);
  // What was chosen before a new check still counts.
  for (const stray of plan.strays) Object.assign(stray, { tags: {}, ...strayChoices.get(stray.key) });
  const unread = plan.strays.filter((stray) => !strayChoices.has(stray.key));
  let done = 0;
  await eachOf(unread, 6, async (stray) => {
    stray.tags = await readTags(bucketFile({ file: stray.key, sizeBytes: stray.size })).catch(() => ({}));
    const tagged = state.programs.find(({ name }) => sameProgram(name, stray.tags.program));
    stray.unknownProgram = stray.tags.program && !tagged ? stray.tags.program : null;
    // The tag says more than the folder. A name nobody knows is not a guess.
    // A file name counts only outside the albums, as in "Water JPMAK.mp3".
    const named = ['Audio', 'Video'].includes(stray.folder) ? readFileName(stray.key.slice(6)).programId : undefined;
    stray.chosen = stray.removed ? '' : (stray.tags.program ? tagged?.id : stray.programId ?? named) ?? '';
    strayChoices.set(stray.key, { tags: stray.tags, chosen: stray.chosen, unknownProgram: stray.unknownProgram });
    say('organize-message', `Reading the tags of files that are not in the app… ${++done} of ${unread.length}`);
  });
  showPlan();
}

const strayChoices = new Map(); // by path, so a second check keeps them

const strayDate = ({ key, tags }) => tags.date ?? readFileName(key.slice(key.lastIndexOf('/') + 1)).date;

/** Every copy that the button would make now, with old and new path. */
function plannedMoves() {
  const chosen = plan.strays.filter(({ chosen: id }) => state.folders[id]);
  return placeMoves(objects, [
    ...plan.moves,
    ...chosen.map((stray) => ({ ...strayMove(stray, state.folders[stray.chosen], strayDate(stray)), stray })),
  ], plan.used);
}

const pathRow = (from, to, facts) => element('div', { className: 'path' },
  element('div', { textContent: from }),
  element('div', {}, element('strong', { textContent: to === from ? '✓ Already in the right folder' : `→ ${to}` })),
  facts && element('div', { className: 'hint', textContent: facts }));

function showPlan() {
  $('plan').hidden = !plan;
  if (!plan) return;
  $('moves').hidden = !plan.moves.length;
  $('strays').hidden = !plan.strays.length;
  $('old-copies').hidden = !plan.oldCopies.length;
  $('old-list').replaceChildren(...plan.oldCopies.map(({ from, to, size }) => pathRow(from, to, formatSize(size))));
  $('delete-old').textContent = `Delete ${count(plan.oldCopies.length, 'old copy').replace('copys', 'copies')} (${formatSize(totalSize(plan.oldCopies))})…`;
  const folders = Map.groupBy(plan.strays, ({ folder }) => folder);
  $('stray-list').replaceChildren(...[...folders].map(([folder, strays]) => strayFolder(folder, strays)));
  showPaths();
}

function strayFolder(folder, strays) {
  const all = element('select');
  all.setAttribute('aria-label', `Program for all files in ${folder || 'the top of the bucket'}`);
  programOptions(all, '', null, 'Choose for all files in this folder');
  all.append(new Option('Leave all where they are', '-'));
  all.addEventListener('change', () => {
    for (const stray of strays) chooseStray(stray, all.value === '-' ? '' : all.value);
    all.value = '';
    showPaths();
  });
  const list = element('div');
  const details = element('details', { open: strays.length <= 50 }, element('summary', { textContent: 'Show the files' }), list);
  const fill = () => { if (details.open && !list.childNodes.length) list.append(...strays.map(strayRow)); showPaths(); };
  details.addEventListener('toggle', fill);
  if (details.open) list.append(...strays.map(strayRow));
  return element('div', { className: 'stray-folder' },
    element('h3', { textContent: `${folder || 'Top of the bucket'} (${count(strays.length, 'file')})` }),
    element('div', { className: 'narrow' }, all), details);
}

function strayRow(stray) {
  stray.select = element('select');
  stray.select.setAttribute('aria-label', `Program for ${stray.key}`);
  stray.select.addEventListener('change', async () => {
    if (stray.select.value === '+new') await addStrayProgram(stray);
    else chooseStray(stray, stray.select.value);
    showPaths();
  });
  stray.path = element('div', { className: 'hint' });
  fillStray(stray);
  const { program, title } = stray.tags;
  return element('div', { className: 'stray' },
    element('div', {}, element('div', { className: 'file-name', textContent: stray.key.slice(stray.key.lastIndexOf('/') + 1) }), stray.path,
      element('div', { className: 'hint', textContent: [
        formatSize(stray.size), program && `Album tag: ${program}`, title && `Title tag: ${title}`,
        stray.removed && 'This page added it before, and it was removed from the app or its upload was not finished',
      ].filter(Boolean).join(' · ') })),
    stray.select);
}

const fillStray = (stray) => programOptions(stray.select, stray.chosen, stray.unknownProgram, 'Leave where it is');

function chooseStray(stray, programId) {
  stray.chosen = programId;
  strayChoices.set(stray.key, { tags: stray.tags, chosen: programId, unknownProgram: stray.unknownProgram });
  if (stray.select) stray.select.value = programId;
}

async function addStrayProgram(stray) {
  const name = stray.unknownProgram;
  try {
    const program = await api('POST', '/api/programs', { form: { name, rj: stray.tags.rj, broadcastTime: stray.tags.time } });
    await loadState();
    for (const other of plan.strays.filter(({ unknownProgram }) => sameProgram(unknownProgram, name))) {
      other.unknownProgram = null;
      chooseStray(other, program.id);
      if (other.select) fillStray(other);
    }
    say('organize-message', `“${name}” is added${program.rj ? ` with RJ ${program.rj}` : ''}. Check its group, RJ, time and thumbnail under Programs.`, 'done');
  } catch (error) {
    fillStray(stray);
    say('organize-message', error.message, 'error');
  }
}

/** The new paths, which depend on all choices: two files can't share a name. */
function showPaths() {
  const moves = plannedMoves();
  const places = new Map(moves.filter(({ stray }) => stray).map(({ stray, to }) => [stray, to]));
  $('move-list').replaceChildren(...moves.filter(({ stray }) => !stray).map(({ from, to, size }) => pathRow(from, to, formatSize(size))));
  for (const stray of plan.strays) {
    if (!stray.path) continue;
    const to = places.get(stray);
    stray.path.textContent = !to ? 'Stays where it is, and not in the app'
      : to === stray.key ? '✓ Already in the right folder. It will be added to the app' : `→ ${to}`;
    stray.path.classList.toggle('chosen', Boolean(to));
  }
  const copied = moves.filter(({ from, to }) => from !== to);
  const size = totalSize(copied);
  const after = totalSize(objects) + size;
  $('plan-summary').textContent = moves.length ? [
    `${count(copied.length, 'file')} will be copied (${formatSize(size)}).`,
    places.size && `${count(places.size, 'file')} will be added to the app.`,
    copied.length && 'The old files stay until you delete them below, so nothing is lost.',
    after > FREE_BYTES && `Your bucket will then hold ${formatSize(after)}. Cloudflare stores 10 GB free and charges for more.`,
  ].filter(Boolean).join(' ') : 'Everything the app uses is in the right folder.';
  showPlanButtons();
}

function showPlanButtons() {
  const moves = plan ? plannedMoves().length : 0;
  $('organize').hidden = !plan;
  $('organize').disabled = organizing || !moves;
  if (!organizing) $('organize').textContent = moves ? `Organize ${count(moves, 'file')}` : 'Nothing to organize';
  $('check').disabled = $('delete-old').disabled = organizing;
  $('check').textContent = plan ? 'Check the bucket again' : 'Check the bucket';
  $('stop-organize').hidden = $('organize-open').hidden = !organizing;
  $('plan').inert = organizing;
}

/** Copies one file inside the bucket, and makes sure that both are the same. */
async function copyFile({ from, to }, onProgress) {
  const { done, same, uploadId, size } = await api('POST', '/api/copies', { from, to });
  if (done && same) return;
  if (!done) {
    try {
      const parts = [];
      for (let part = 1; (part - 1) * state.partBytes < size; part++) {
        const send = () => api('POST', '/api/copies/part', { from, to, uploadId, part });
        if (stopOrganizing) throw new Error('Stopped.');
        const { partNumber, etag } = await send().catch(send);
        parts.push({ partNumber, etag });
        onProgress(Math.min(1, part * state.partBytes / size));
      }
      const complete = () => api('POST', '/api/copies/complete', { from, to, uploadId, parts });
      if ((await complete().catch(complete)).same) return;
    } catch (error) {
      api('POST', '/api/copies/discard', { from, to, uploadId }).catch(() => {});
      throw error;
    }
  }
  if (await sameBytes(from, to, size)) return;
  await api('POST', '/api/copies/discard', { from, to });
  throw new Error('The copy was not the same as the original, so it was thrown away. Please try again.');
}

async function sameBytes(from, to, size) {
  for (let start = 0; start < size; start += state.partBytes) {
    const [a, b] = await Promise.all([from, to].map(async (file) =>
      new Uint8Array(await bucketFile({ file, sizeBytes: size }).slice(start, start + state.partBytes).arrayBuffer())));
    if (a.length !== b.length || a.some((byte, index) => byte !== b[index])) return false;
  }
  return true;
}

/** Adds a file that was already in the bucket, with the details in its tags. */
async function addStray(stray, file) {
  const { key, tags, chosen } = stray;
  const named = readFileName(key.slice(key.lastIndexOf('/') + 1));
  const program = programOf(chosen);
  const picture = tags.picture && await preparePicture(tags.picture).catch(() => null);
  const form = {
    programId: chosen,
    title: (tags.title || named.title || program.name).slice(0, 200),
    number: tags.number, date: strayDate(stray),
    guest: tags.guest?.slice(0, 200), description: tags.description?.slice(0, 2000),
    rj: program.rj ?? tags.rj, time: program.broadcastTime ?? tags.time,
    artwork: picture ? await sendArtwork(picture, chosen) : undefined,
  };
  const durationSeconds = await readDuration(mediaAddress(file), /\.(mp4|m4v|mov)$/i.test(file));
  const save = () => api('POST', '/api/episodes', { file, durationSeconds, form, found: true });
  await save().catch(save);
}

async function organize() {
  const moves = plannedMoves();
  const failed = [];
  let copied = []; // the app doesn't use these yet
  let done = 0;
  const tellApp = async () => {
    if (!copied.length) return;
    const files = copied.map(({ from, to }) => ({ from, to }));
    const save = () => api('POST', '/api/moves', { files });
    await save().catch(save);
    done += copied.length;
    copied = [];
  };
  for (const [index, move] of moves.entries()) {
    if (stopOrganizing) break;
    const progress = (part) => {
      $('organize').textContent = `Organizing ${index + 1} of ${moves.length}…`;
      say('organize-message', `Copying and checking ${move.from}${part ? ` (${Math.floor(part * 100)}%)` : ''}`);
    };
    progress(0);
    try {
      if (move.from !== move.to) await copyFile(move, progress);
      if (move.stray) {
        await addStray(move.stray, move.to);
        done++;
      } else copied.push(move);
    } catch (error) {
      if (!stopOrganizing) failed.push(`${move.from}: ${error.message}`);
    }
    // A few at a time, because R2 takes one catalog change a second.
    if (copied.length === 10) await tellApp();
  }
  await tellApp();
  await checkBucket();
  const text = [
    `${count(done, 'file')} organized${done ? ' and the app’s list is updated' : ''}.`,
    stopOrganizing && done + failed.length < moves.length && 'Stopped. Press Organize to go on.',
    failed.length && `${count(failed.length, 'file')} failed and stayed as before. ${failed.slice(0, 3).join(' ')}`,
    done && plan.oldCopies.length && 'Restart the app and play a few recordings. The old copies are listed below.',
  ].filter(Boolean).join(' ');
  say('organize-message', text, failed.length ? 'error' : 'done');
}

$('check').addEventListener('click', () => whileOrganizing(async () => {
  await checkBucket();
  const { missing } = plan;
  say('organize-message', missing.length ? `The app lists ${count(missing.length, 'file')} that ${missing.length === 1 ? 'is' : 'are'} not in the bucket: ${listOf(missing)}.` : '', 'error');
}));
$('organize').addEventListener('click', () => whileOrganizing(organize));
$('stop-organize').addEventListener('click', () => { stopOrganizing = true; });

$('delete-old').addEventListener('click', () => {
  say('delete-message');
  $('delete-text').textContent = `This deletes ${plan.oldCopies.length === 1 ? 'one old file' : `${plan.oldCopies.length} old files`} from your R2 bucket for good. The app already uses the new copies.`;
  $('delete-dialog').showModal();
});
$('delete-confirm').addEventListener('click', () => withButton($('delete-confirm'), 'delete-message', async () => {
  const pairs = plan.oldCopies.map(({ from, to }) => ({ from, to }));
  let deleted = 0;
  for (let start = 0; start < pairs.length; start += 20) {
    deleted += (await api('POST', '/api/old-copies/delete', { files: pairs.slice(start, start + 20) })).deleted.length;
  }
  $('delete-dialog').close();
  await whileOrganizing(async () => {
    await checkBucket();
    say('organize-message', `${count(deleted, 'old file')} deleted.${plan.oldCopies.length ? ' The others changed since the check, so they stayed.' : ''}`, 'done');
  });
}));

// ---------- Removing, tabs and start

let removing = null;
function openRemove(name, explanation, address, messageId) {
  removing = { name, address, messageId };
  say('remove-message');
  $('remove-text').textContent = `“${name}”: ${explanation}`;
  $('remove-dialog').showModal();
}
$('remove-confirm').addEventListener('click', () => withButton($('remove-confirm'), 'remove-message', async () => {
  await api('DELETE', removing.address);
  $('remove-dialog').close();
  say(removing.messageId, `“${removing.name}” is removed.`, 'done');
  await loadState();
}));

for (const button of document.querySelectorAll('[data-close]')) {
  button.addEventListener('click', () => button.closest('dialog').close());
}
const tabs = [...document.querySelectorAll('[data-tab]')];
for (const button of tabs) {
  button.addEventListener('click', () => {
    for (const other of tabs) {
      other.removeAttribute('aria-current');
      $(`tab-${other.dataset.tab}`).hidden = other !== button;
    }
    button.setAttribute('aria-current', 'page');
  });
}

loadState().then(() => {
  $('load-message').hidden = true;
  $('tab-upload').hidden = false;
}, (error) => say('load-message', error.message, 'error'));
