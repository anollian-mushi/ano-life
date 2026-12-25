import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import { createCipheriv, pbkdf2Sync, randomBytes } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';
import vm from 'node:vm';
process.env.TZ = 'Africa/Dar_es_Salaam';
const here = fileURLToPath(new URL('.', import.meta.url)), src = name => readFileSync(`${here}../src/${name}`, 'utf8'), NOW = '2026-12-25T11:20:00';
let failed = 0; const test = async (name, work) => { try { await work(); console.log('ok   ', name); } catch (e) { failed++; console.log('WRONG', name, '\n     ', e.message.split('\n').slice(0, 12).join('\n      ')); } };

execFileSync('python3', [`${here}../build.py`, '--demo']);
const page = readFileSync(`${here}../build/AnoLife-Demo.html`, 'utf8'), constants = page.match(/const QUOTES = .*/)[0];
const world = vm.createContext({ Intl, Date, Math, console }); vm.runInContext(['const state = { now: new Date() };', constants, src('palette.js'), src('art.js'), src('data.js'), src('demo.js')].join('\n').replace(/^(const|let) /gm, 'var '), world);
const now = new Date(NOW), doc = JSON.parse(JSON.stringify(world.demoDocument(now)));

await test('the money rules give what AnoCore gives', () => {
  const r = world.moneyReport(doc, 'TZS', now), amount = u => String(u / 10000);
  const expected = { now: now.getTime() / 1000 - 978307200, balance: amount(r.balance), netWorth: amount(r.netWorth), setAside: amount(r.setAside), income: amount(r.months[5].income), spent: amount(r.months[5].spent), categories: r.categories.map(([n, u]) => [n, amount(u)]),
    interest: r.loans.map(l => amount(l.interest)), streak: world.streak(doc, now), quotes: Object.fromEntries([-400, -1, 0, 1, 700].map(n => [n, world.quoteOfTheDay(world.addDays(now, n), undefined, doc.settings.hiddenQuotes)[0]])) };
  const text = JSON.stringify(expected, null, 1) + '\n', demo = JSON.stringify(doc, null, 1) + '\n';
  if (process.argv.includes('--write')) { writeFileSync(`${here}expected.json`, text); writeFileSync(`${here}demo.json`, demo); }
  assert.equal(readFileSync(`${here}expected.json`, 'utf8'), text); assert.equal(readFileSync(`${here}demo.json`, 'utf8'), demo);
});
await test('the colours are those of the app', () => {
  const swift = readFileSync(`${here}../../ios/AnoLifeShared/Palette.swift`, 'utf8').match(/static let all[\s\S]*?\n    \]/)[0].split('Palette(id:').slice(1);
  assert.equal(swift.length, world.PALETTES.length);
  swift.forEach((text, i) => { const p = world.PALETTES[i], numbers = [...text.matchAll(/0x[0-9A-F]{6}/g)].map(m => parseInt(m[0]));
    const mine = [...(/ink: navy/.test(text) ? [] : [p.ink]), ...p.glass, p.home, p.faith, ...p.funds, ...p.cinema, ...p.day, ...p.diary, ...p.mind, p.gold]; assert.ok(text.includes(`"${p.id}"`)); assert.deepEqual([...mine], numbers); });
});
await test('a name gives the window that the app draws', () => { assert.equal(world.roseSeed(''), 7); assert.equal(world.roseSeed('Neema'), world.roseSeed('neema 2')); assert.equal(world.rosePieces('Neema').length, 8 + 16 * 2 + 24 * 2 + 32 * 4); });
await test('halves go to the even neighbour', () => assert.deepEqual([.5, 1.5, 2.5, 2.4, 2.6].map(world.halfEven), [0, 2, 2, 2, 3]));
await test('search finds every kind and needs all words', () => { const kinds = t => [...new Set(world.searchAll(doc, t).map(f => f.kind))]; assert.deepEqual(kinds('asha gift'), ['Task']); assert.ok(['Movie', 'Series'].every(k => kinds('r').includes(k))); assert.deepEqual(kinds('zzz'), []); assert.deepEqual(kinds('goat'), ['Diary']); });

const { chromium } = createRequire(import.meta.url)('playwright'), browser = await chromium.launch(), PASSWORD = 'Ein Ü and spaces';
const seal = (key, plain, label) => { const iv = randomBytes(12), c = createCipheriv('aes-256-gcm', key, iv); if (label) c.setAAD(Buffer.from(label)); return Buffer.concat([iv, c.update(plain), c.final(), c.getAuthTag()]); };
function lock(document, rounds = 600000) { const salt = randomBytes(16); return JSON.stringify({ format: 'com.anodomino.anolife.backup.locked', version: 1, salt: salt.toString('base64'), rounds, sealed: seal(pbkdf2Sync(PASSWORD.normalize('NFKC'), salt, rounds, 32, 'sha256'), Buffer.from(JSON.stringify(document))).toString('base64') }); }
function lockMedia(name, data, piece) { const salt = randomBytes(16), rounds = 1000, key = pbkdf2Sync(PASSWORD.normalize('NFKC'), salt, rounds, 32, 'sha256'), u32 = n => { const b = Buffer.alloc(4); b.writeUInt32BE(n); return b; }, out = [Buffer.from('ANOMEDIA1'), salt, u32(rounds)];
  for (let i = 0, at = 0; at < data.length; i++, at += piece) { const s = seal(key, data.subarray(at, at + piece), `${name}/${i}/${at + piece >= data.length}`); out.push(u32(s.length), s); } return Buffer.concat(out); }
/** A page whose folder picker answers with a folder that holds `files`. */
async function open(files) {
  const context = await browser.newContext({ viewport: { width: 1440, height: 900 } }), p = await context.newPage(), problems = []; p.setDefaultTimeout(8000); p.on('pageerror', e => problems.push(e.message)); p.on('request', r => /^(file|data|blob):/.test(r.url()) || problems.push(`asked for ${r.url()}`));
  await p.goto(`file://${here}../build/AnoLife.html`);
  await p.evaluate(list => { const file = (name, data) => ({ kind: 'file', name, getFile: async () => new File([Uint8Array.from(atob(data), c => c.charCodeAt(0))], name, { lastModified: name === 'From iPhone.json' ? 9e12 + data.length : 1 }) });
    const dir = (name, items) => ({ kind: 'directory', name, items, async queryPermission() { return 'granted'; }, async removeEntry(n) { delete this.items[n]; }, async *entries() { yield* Object.entries(this.items).map(([n, v]) => [n, typeof v === 'string' ? file(n, v) : dir(n, v)]); }, async getFileHandle(n, o) { if (typeof this.items[n] !== 'string') { if (!o?.create) throw new DOMException('no', 'NotFoundError'); this.items[n] = ''; } const items = this.items; return { ...file(n, this.items[n]), createWritable: async () => ({ write: async x => { items[n] = btoa(String.fromCharCode(...new TextEncoder().encode(x))); }, close: async () => {} }) }; } });
    window.testFolder = dir('AnoLife', list); window.showDirectoryPicker = async () => window.testFolder; memory.set = async () => {}; }, files);
  return { p, problems, close: () => context.close() };
}
const b64 = x => Buffer.from(x).toString('base64'), named = (n, at) => ({ ...doc, settings: { ...doc.settings, displayName: n }, createdAt: at ?? doc.createdAt });
await test('the newest backup of the folder opens, and a newer one by itself', async () => {
  const { p, problems, close } = await open({ 'AnoLife-Backup-2026-12-20-090000.json': b64(JSON.stringify(named('Old'))), 'AnoLife-Backup-2026-12-24-210000.json': b64(JSON.stringify(named('New'))), 'notes.txt': b64('x') });
  await p.getByRole('button', { name: 'Choose the folder' }).click(); await p.getByText('Good', { exact: false }).first().waitFor(); assert.match(await p.locator('.hello b').innerText(), /, New$/);
  await p.evaluate(d => { window.testFolder.items['AnoLife-Backup-2026-12-25-100000.json'] = d; return refresh(); }, b64(JSON.stringify(named('Newest')))); assert.match(await p.locator('.hello b').innerText(), /, Newest$/);
  await p.evaluate(() => { window.testFolder.items['AnoLife-Backup-2026-12-26-100000.json'] = btoa('{ half'); return refresh(); }); assert.match(await p.locator('.hello b').innerText(), /, Newest$/, 'A file that is still arriving changes nothing');
  assert.deepEqual(problems, []); await close();
});
await test('a locked backup opens only with its password, also its photos', async () => {
  const id = 'ABCDEF00-0000-4000-8000-000000000001', voice = 'ABCDEF00-0000-4000-8000-000000000002', png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', 'base64'), d = structuredClone(doc); d.diary.entries[0].date = Date.now() / 1000 - 978307200;
  d.diary.entries[0].media = [{ id, kind: 'photo', fileExtension: 'png', position: 0 }, { id: voice, kind: 'audio', fileExtension: 'm4a', position: 1 }];
  const { p, problems, close } = await open({ Backups: { 'AnoLife-Backup-2026-12-24-210000.json': b64(lock(d)), 'AnoLife Media': { [`${id}.png.anolocked`]: b64(lockMedia(`${id}.png`, png, 30)) } } });
  await p.getByRole('button', { name: 'Choose the folder' }).click(); await p.getByLabel('Backup password').fill('wrong'); await p.getByRole('button', { name: 'Open', exact: true }).click(); await p.getByText('does not open this backup').waitFor();
  await p.getByLabel('Backup password').fill(PASSWORD); await p.getByRole('button', { name: 'Open', exact: true }).click(); await p.getByRole('button', { name: 'AnoDiary' }).click();
  await p.locator('.media img').waitFor(); await p.waitForFunction(() => document.querySelector('.media img').naturalWidth === 1); await p.getByText('Voice note: not in this folder').waitFor(); assert.deepEqual(problems, []); await close();
});
await test('problems are explained', async () => {
  for (const [files, text] of [[{ 'a.txt': b64('x') }, 'There is no backup in this folder'], [{ 'AnoLife-Backup-2026-12-24-210000.json': b64('{"format":"x"}') }, 'not a backup of AnoLife'], [{ 'AnoLife-Backup-2026-12-24-210000.json': b64(JSON.stringify({ ...doc, version: 99 })) }, 'newer AnoLife'],
    [{ 'AnoLife-Backup-2026-12-24-210000.json': b64('{') }, 'damaged'], [{ '.AnoLife-Backup-2026-12-24-210000.json.icloud': b64('x') }, 'still in the cloud']]) { const { p, close } = await open(files); await p.getByRole('button', { name: 'Choose the folder' }).click(); await p.getByText(text).waitFor({ timeout: 4000 }); await close(); }
});
await test('an old backup without the newer parts opens on every page', async () => {
  const { p, problems, close } = await open({ 'AnoLife-Backup-2025-01-01-000000.json': b64(JSON.stringify({ format: doc.format, version: 1, createdAt: 1, appVersion: '0.1.0', settings: { displayName: '', appearance: 'dark' }, tasks: doc.tasks.slice(0, 1) })) });
  await p.getByRole('button', { name: 'Choose the folder' }).click(); for (const n of ['AnoDay', 'AnoFunds', 'AnoMind', 'AnoCinema', 'AnoDiary', 'AnoFaith', 'Home']) await p.getByRole('button', { name: n, exact: true }).click(); assert.deepEqual(problems, []); await close();
});
await test('text from a backup is never run', async () => {
  const bad = '<img src=x onerror="window.hacked=1">', d = structuredClone(doc); d.settings.displayName = bad; d.tasks[0].title = bad; d.mind.notes[0].body = bad; d.cinema.movies[0].title = bad; d.diary.entries[0].text = bad;
  const { p, problems, close } = await open({ 'AnoLife-Backup-2026-12-24-210000.json': b64(JSON.stringify(d)) }); await p.getByRole('button', { name: 'Choose the folder' }).click();
  for (const n of ['AnoDay', 'AnoMind', 'AnoCinema', 'AnoDiary']) await p.getByRole('button', { name: n, exact: true }).click(); await p.getByLabel('Search everything').fill('onerror'); await p.waitForTimeout(200); assert.equal(await p.evaluate(() => window.hacked), undefined); assert.deepEqual(problems, []); await close();
});
await test('searching, months, dialogs and the keyboard', async () => {
  const { p, problems, close } = await open({ 'AnoLife-Backup-2026-12-24-210000.json': b64(JSON.stringify(doc)) }); await p.getByRole('button', { name: 'Choose the folder' }).click(); await p.locator('.hello').waitFor();
  await p.keyboard.press('Meta+f'); await p.keyboard.type('photosynthesis works'); await p.getByText('1 result').waitFor(); await p.locator('.results button').click(); await p.getByRole('heading', { name: 'How photosynthesis works' }).waitFor(); assert.equal(await p.getByLabel('Search everything').inputValue(), '');
  await p.getByRole('button', { name: 'Flashcards' }).click(); await p.locator('.card summary').first().click(); await p.getByRole('button', { name: 'AnoFunds' }).click(); await p.getByRole('button', { name: 'Earlier' }).click(); await p.getByRole('button', { name: 'All', exact: true }).click(); await p.getByText('Start', { exact: true }).waitFor();
  await p.getByRole('button', { name: 'AnoCinema' }).click(); await p.locator('.go').first().click(); await p.getByRole('dialog').waitFor(); await p.keyboard.press('Escape'); await p.getByRole('dialog').waitFor({ state: 'detached' }); assert.deepEqual(problems, []); await close();
});
const LINK = 'AnoLife Mac', changesOf = p => p.evaluate(() => Object.entries(testFolder.items['AnoLife Mac']).filter(([n]) => n.startsWith('Change-')).sort().map(([, d]) => JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(d), c => c.charCodeAt(0))))));
const NEWDOC = { ...doc, createdAt: Date.now() / 1000 - 978307200 - 60 }, made = {};
await test('without the link nothing can be written, and the page says how', async () => {
  const { p, close } = await open({ 'AnoLife-Backup-2026-12-24-210000.json': b64(JSON.stringify(doc)) }); await p.getByRole('button', { name: 'Choose the folder' }).click(); await p.getByRole('button', { name: 'New', exact: true }).click(); await p.getByText('Switch on “Write from my Mac”').waitFor(); await close();
});
await test('every kind can be written, is shown at once and can be taken back', async () => {
  const { p, problems, close } = await open({ 'AnoLife-Backup-2026-12-24-210000.json': b64(JSON.stringify(named('Backup'))), [LINK]: { 'From iPhone.json': b64(JSON.stringify(NEWDOC)) } }); await p.getByRole('button', { name: 'Choose the folder' }).click(); assert.match(await p.locator('.hello b').innerText(), /Neema/, 'The file that the iPhone keeps up to date is newer than a backup');
  const write = async (kind, fill) => { await p.getByRole('button', { name: 'New', exact: true }).click(); await p.getByRole('group', { name: 'Kind' }).getByRole('button', { name: kind }).click(); await fill(p.getByRole('dialog')); await p.getByRole('button', { name: 'Save', exact: true }).click(); await p.getByRole('dialog').waitFor({ state: 'detached' }); };
  await write('Task', async d => { await d.getByLabel('What', { exact: true }).fill('Call the plumber'); await d.getByLabel('Day', { exact: true }).fill('2027-01-31'); await d.getByLabel('Reminder').fill('2027-01-31T08:15'); await d.getByLabel('Category').fill('Home'); await d.getByLabel('Repeat').selectOption('monthly'); await d.getByLabel('Important').check(); });
  await write('Plan', async d => { await d.getByLabel('What', { exact: true }).fill('Night train'); await d.getByLabel('Day', { exact: true }).fill('2027-01-05'); await d.getByLabel('From').fill('22:00'); await d.getByLabel('Until').fill('06:30'); });
  await write('Note', async d => { await d.getByLabel('Title').fill('Swahili ü “quotes”'); await d.getByLabel('Text').fill('Line one\nLine two'); });
  await write('Diary', async d => { await d.getByLabel('What happened?').fill('Rain at last'); await d.getByText('🙂').click(); });
  await write('Expense', async d => { await d.getByLabel('Amount').fill('12,500.50'); await d.getByLabel('Category').fill('Food'); await d.getByLabel('For what').fill('Mangoes'); });
  await write('Income', async d => { await d.getByLabel('Amount').fill('80000'); await d.getByLabel('Category').fill('Salary'); });
  await p.getByRole('button', { name: 'AnoDay' }).click(); await p.getByText('Call the plumber').first().waitFor(); await p.getByRole('button', { name: 'Mark Water the garden as done' }).click();
  await p.getByRole('button', { name: 'AnoMind' }).click(); await p.locator('.notes nav button', { hasText: 'Ideas for the garden' }).click(); await p.getByRole('button', { name: 'Change this note' }).click(); await p.getByLabel('Text').fill('Changed on the Mac'); await p.getByRole('button', { name: 'Save changes' }).click(); await p.getByRole('dialog').waitFor({ state: 'detached' });
  await p.getByRole('button', { name: 'Change this note' }).click(); await p.getByLabel('Text').fill('Changed twice'); await p.getByRole('button', { name: 'Save changes' }).click(); await p.locator('.notes article').getByText('Changed twice').waitFor();
  const list = await changesOf(p); assert.equal(list.length, 8, 'Changing a note again replaces the first change'); for (const c of list) made[c.transaction?.kind || ['task', 'activity', 'note', 'entry', 'tick'].find(k => c[k]) + (c.note && doc.mind.notes.some(n => n.id === c.note.id) ? 'Changed' : '')] = c;
  assert.equal(made.expense.transaction.amount, '12500.5'); assert.equal(made.task.task.recurrence, 'monthly/1/31'); assert.equal(made.activity.activity.end - made.activity.activity.start, 8.5 * 3600); assert.equal(made.noteChanged.note.body, 'Changed twice');
  await p.getByRole('button', { name: '8 waiting for your iPhone' }).click(); await p.locator('li', { hasText: 'Night train' }).getByRole('button', { name: 'Take back' }).click(); await p.keyboard.press('Escape'); await p.getByRole('button', { name: '7 waiting for your iPhone' }).waitFor();
  await p.getByRole('button', { name: 'AnoDay' }).click(); await p.locator('details').evaluateAll(l => l.forEach(d => { d.open = true; })); await p.getByRole('button', { name: 'Mark Water the garden as not done' }).click(); await p.getByRole('button', { name: '6 waiting for your iPhone' }).waitFor();
  // The iPhone takes one over: first its new state arrives, then the file goes.
  await p.evaluate(([d, id]) => { const l = testFolder.items['AnoLife Mac']; l['From iPhone.json'] = d; for (const [n, x] of Object.entries(l)) if (n.startsWith('Change-') && new TextDecoder().decode(Uint8Array.from(atob(x), c => c.charCodeAt(0))).includes(id)) delete l[n]; return refresh(); }, [b64(JSON.stringify({ ...NEWDOC, createdAt: Date.now() / 1000 - 978307200 + 5, tasks: [...doc.tasks, made.task.task] })), made.task.task.id]);
  await p.getByRole('button', { name: '5 waiting for your iPhone' }).waitFor(); assert.equal(await p.locator('.tasks b', { hasText: 'Call the plumber' }).count(), 1, 'Once, not twice'); assert.deepEqual(problems, []); await close();
});
let lockedChange;
await test('with a password, what is written is locked too', async () => {
  const { p, problems, close } = await open({ [LINK]: { 'From iPhone.json': b64(lock(NEWDOC)) } }); await p.getByRole('button', { name: 'Choose the folder' }).click(); await p.getByLabel('Backup password').fill(PASSWORD); await p.getByRole('button', { name: 'Open', exact: true }).click(); await p.getByRole('button', { name: 'New', exact: true }).click(); await p.getByLabel('What', { exact: true }).fill('Secret plan'); await p.getByRole('button', { name: 'Save', exact: true }).click(); await p.getByRole('dialog').waitFor({ state: 'detached' });
  [lockedChange] = await changesOf(p); assert.equal(lockedChange.format, 'com.anodomino.anolife.backup.locked'); assert.ok(!JSON.stringify(lockedChange).includes('Secret')); await p.evaluate(() => { state.waiting = []; return lookForChanges(); }); assert.equal(await p.evaluate(() => state.waiting[0].change.task.title), 'Secret plan'); assert.deepEqual(problems, []); await close();
});
await test('amounts are exact or refused', async () => {
  const { p, close } = await open({}); const amount = (t, c = 'TZS') => p.evaluate(([t, c]) => { try { return exactAmount(t, c); } catch { return null; } }, [t, c]);
  assert.deepEqual(await Promise.all([['12500'], ['12,500'], ['1,234,567.80'], ['12 500'], ['3,5'], ['0'], ['-5'], ['abc'], ['1.234'], ['5.5', 'UGX'], ['007'], ['1e5']].map(a => amount(...a))), ['12500', '12500', '1234567.8', '12500', '3.5', null, null, null, null, null, '7', null]); await close();
});
if (process.argv.includes('--write')) writeFileSync(`${here}changes.json`, JSON.stringify({ password: PASSWORD, plain: Object.values(made), locked: lockedChange }, null, 1) + '\n');
await browser.close(); console.log(failed ? `${failed} wrong` : 'All right'); process.exit(failed ? 1 : 0);
