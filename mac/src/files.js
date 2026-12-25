// Opening backups. Nothing leaves this Mac: the page has no permission to contact the internet.
const FORMAT = 'com.anodomino.anolife.backup', NEWEST_FORMAT = 11, MEDIA_FOLDER = 'AnoLife Media', LINK_FOLDER = 'AnoLife Mac', FROM_PHONE = 'From iPhone.json', CHANGE_FORMAT = 'com.anodomino.anolife.mac-change';
class Problem extends Error { constructor(kind, message) { super(message); this.kind = kind; } }

// A small store of this browser, for the chosen folder and, if wanted, the password in a form that cannot be read out.
const memory = {
  open: () => new Promise((yes, no) => { const r = indexedDB.open('anolife', 1); r.onupgradeneeded = () => r.result.createObjectStore('kept'); r.onsuccess = () => yes(r.result); r.onerror = () => no(r.error); }),
  async use(mode, work) { const db = await this.open(); return new Promise((yes, no) => { const t = db.transaction('kept', mode), r = work(t.objectStore('kept')); t.oncomplete = () => { db.close(); yes(r.result); }; t.onerror = () => no(t.error); }); },
  get(key) { return this.use('readonly', s => s.get(key)).catch(() => undefined); },
  set(key, value) { return this.use('readwrite', s => s.put(value, key)).catch(() => undefined); },
  remove(key) { return this.use('readwrite', s => s.delete(key)).catch(() => undefined); },
};

const bytesOf = text => Uint8Array.from(atob(text), c => c.charCodeAt(0));
// The same letters can be typed as different characters; the app makes them equal in the same way.
const passwordKey = text => crypto.subtle.importKey('raw', new TextEncoder().encode(text.normalize('NFKC')), 'PBKDF2', false, ['deriveKey']);
const cipherKey = (password, salt, rounds) => crypto.subtle.deriveKey({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations: rounds }, password, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
// Apple's "combined" form: 12 bytes nonce, then the text with its seal.
const unseal = (key, sealed, label) => crypto.subtle.decrypt({ name: 'AES-GCM', iv: sealed.subarray(0, 12), ...(label ? { additionalData: new TextEncoder().encode(label) } : {}) }, key, sealed.subarray(12));

function check(doc) {
  if (!doc || doc.format !== FORMAT) throw new Problem('other', 'This is not a backup of AnoLife.');
  if (doc.version > NEWEST_FORMAT) throw new Problem('newer', 'This backup comes from a newer AnoLife. Get the newest page for the Mac.');
  // Lists that older versions did not have.
  const empty = { activities: [], goals: [], money: { transactions: [], repeating: [], budgets: [], savings: [], investments: [], loans: [] }, mind: { subjects: [], notes: [], cards: [], quizzes: [], triviaAttempts: [] },
    cinema: { movies: [], collections: [], nights: [] }, faith: { entries: [], practices: [] }, diary: { entries: [] } };
  for (const [k, v] of Object.entries(empty)) doc[k] = Array.isArray(v) ? doc[k] || v : { ...v, ...doc[k] };
  if (!Array.isArray(doc.tasks) || !doc.settings) throw new Problem('damaged', 'This backup is damaged.');
  return doc;
}

async function readBackup(file, password) {
  let raw;
  try { raw = JSON.parse(await file.text()); } catch (e) {
    if (e instanceof SyntaxError) throw new Problem('damaged', `${file.name} is damaged, or iCloud has not finished downloading it.`);
    throw new Problem('missing', 'iCloud has not downloaded this backup yet. Open the folder in Finder and tap the little cloud.');
  }
  const locked = raw.format === FORMAT + '.locked';
  return { doc: check(locked ? await unlock(raw, password) : raw), locked };
}
async function unlock(raw, password) {
  if (raw.version > 1 || !(raw.rounds >= 100000 && raw.rounds <= 5000000)) throw new Problem('damaged', 'This locked backup cannot be read.');
  if (!password) throw new Problem('password', '');
  let plain;
  try { plain = await unseal(await keyFor(password, raw.salt, raw.rounds), bytesOf(raw.sealed)); } catch { throw new Problem('password', 'That password does not open this backup.'); }
  return JSON.parse(new TextDecoder().decode(plain));
}
// Making a key takes a moment on purpose, so each one is made once.
const keys = new Map(), keyFor = (password, salt, rounds) => { const id = `${salt}/${rounds}`; if (keys.password !== password) { keys.clear(); keys.password = password; } if (!keys.has(id)) keys.set(id, cipherKey(password, bytesOf(salt), rounds)); return keys.get(id); };
const base64 = bytes => { let s = ''; for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768)); return btoa(s); };
const ownSalt = base64(crypto.getRandomValues(new Uint8Array(16)));
/** The form that BackupLock in the app opens. */
async function lock(value, password) {
  const iv = crypto.getRandomValues(new Uint8Array(12)), sealed = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await keyFor(password, ownSalt, 600000), new TextEncoder().encode(JSON.stringify(value)))), all = new Uint8Array(12 + sealed.length);
  all.set(iv); all.set(sealed, 12); return { format: FORMAT + '.locked', version: 1, salt: ownSalt, rounds: 600000, sealed: base64(all) };
}

const folder = {
  handle: null, media: null, link: null, keys: new Map(),
  async list(dir) { const found = [], inner = []; for await (const [name, item] of dir.entries()) { if (item.kind === 'directory') inner.push(item); else if (/^\.?AnoLife-Backup-.*\.json(\.icloud)?$/.test(name)) found.push([name, item]); } return { found, inner }; },
  /** The newest backup of the folder, or of a folder inside it. The names contain the date. */
  async newest() {
    let { found, inner } = await this.list(this.handle); const sides = l => { this.media = l.find(d => d.name === MEDIA_FOLDER) || null; this.link = l.find(d => d.name === LINK_FOLDER) || null; }; sides(inner);
    for (const dir of found.length ? [] : inner) { const deeper = await this.list(dir); if (deeper.found.length) { found = deeper.found; sides(deeper.inner); break; } }
    // With the link switched on, the iPhone keeps one file up to date. It is newer than the last backup, unless the link was switched off.
    const live = await this.fromPhone(); if (live && !found.length) return live;
    if (!found.length) throw new Problem('empty', 'There is no backup in this folder. Choose the folder that AnoLife on your iPhone saves to, or make a backup there first.');
    const clean = n => n.replace(/^\./, '').replace(/\.icloud$/, '');
    found.sort((a, b) => clean(a[0]) < clean(b[0]) ? 1 : -1);
    if (live && (found[0][0].endsWith('.icloud') || (await live.getFile()).lastModified >= (await found[0][1].getFile()).lastModified)) return live;
    if (found[0][0].endsWith('.icloud')) throw new Problem('missing', 'Your newest backup is still in the cloud. Open the folder in Finder and tap the little cloud beside it.');
    return found[0][1];
  },
  async fromPhone() { try { return this.link && await this.link.getFileHandle(FROM_PHONE); } catch { return null; } },
  /** What was written here and is still waiting for the iPhone, oldest first. */
  async waiting(password) {
    const list = []; if (!this.link) return list;
    for await (const [name, item] of this.link.entries()) if (/^Change-.*\.json$/.test(name)) try { const raw = JSON.parse(await (await item.getFile()).text()), change = raw.format === FORMAT + '.locked' ? await unlock(raw, password) : raw; if (change.format === CHANGE_FORMAT) list.push({ name, change }); } catch {}
    return list.sort(by(x => x.name));
  },
  async mayWrite() { return !!this.link && (await this.link.queryPermission({ mode: 'readwrite' }) === 'granted' || await this.link.requestPermission({ mode: 'readwrite' }) === 'granted'); },
  async write(name, value) { const out = await (await this.link.getFileHandle(name, { create: true })).createWritable(); await out.write(JSON.stringify(value)); await out.close(); },
  /** A photo, video or voice note of the diary as an address the page can show. Null when it is not in the folder. */
  async mediaURL(item, password) {
    const ext = String(item.fileExtension).toLowerCase(); if (!this.media || !/^[a-z0-9]{1,8}$/.test(ext)) return null;
    const name = `${String(item.id).toUpperCase()}.${ext}`, type = { jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', heic: 'image/heic', m4a: 'audio/mp4', mp4: 'video/mp4', mov: 'video/quicktime' }[ext] || '';
    try { return URL.createObjectURL(new Blob([await (await this.media.getFileHandle(name)).getFile()], { type })); } catch {}
    let file; try { file = await (await this.media.getFileHandle(`${name}.anolocked`)).getFile(); } catch { return null; }
    if (!password) return null;
    const read = async (from, count) => new Uint8Array(await file.slice(from, from + count).arrayBuffer()), number = b => new DataView(b.buffer).getUint32(0);
    if (new TextDecoder().decode(await read(0, 9)) !== 'ANOMEDIA1') return null;
    const salt = await read(9, 16), rounds = number(await read(25, 4)), id = salt.join(); if (rounds < 1 || rounds > 5000000) return null;
    if (!this.keys.has(id)) this.keys.set(id, cipherKey(password, salt, rounds));
    const key = await this.keys.get(id), parts = [];
    for (let at = 29, i = 0; at < file.size; i++) { const size = number(await read(at, 4)); at += 4; if (size > 4 * 1024 * 1024 + 64) return null; parts.push(await unseal(key, await read(at, size), `${name}/${i}/${at + size >= file.size}`)); at += size; }
    return URL.createObjectURL(new Blob(parts, { type }));
  },
};
