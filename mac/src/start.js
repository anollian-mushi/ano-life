// The first page: choosing the folder, the password, and looking for newer backups.
async function start() {
  Object.assign(state, { doc: null, query: '', section: 'home', movie: null }); clearInterval(folder.timer);
  const saved = await memory.get('folder'), canChoose = 'showDirectoryPicker' in window;
  welcome({ heading: 'Your life, on the big screen', text: canChoose ? 'Choose the folder in iCloud Drive where AnoLife on your iPhone saves its backups. This page sends nothing to the internet.' : 'This browser can only open one file. In Google Chrome you can choose the folder once, and new backups open by themselves.' },
    saved && h('button.main', { on: { click: () => tryTo(async () => { if (await saved.requestPermission({ mode: 'read' }) !== 'granted') throw new Problem('other', 'Chrome needs your permission to open the folder.'); folder.handle = saved; await openNewest(); }) } }, icon('folder'), `Open “${saved.name}”`),
    canChoose && h('button' + (saved ? '.second' : '.main'), { on: { click: () => tryTo(async () => { folder.handle = await showDirectoryPicker({ id: 'anolife', mode: 'read' }); await memory.set('folder', folder.handle); await openNewest(); }) } }, saved ? 'Choose another folder' : [icon('folder'), 'Choose the folder']),
    h('label.second' + (canChoose ? '' : '.main'), {}, 'Open a single backup file', h('input', { type: 'file', accept: '.json', on: { change: e => { const f = e.target.files[0]; if (f) tryTo(async () => { Object.assign(folder, { handle: null, media: null, link: null }); state.waiting = []; await openFile(f); }); } } })));
}
function welcome({ heading, text, problem }, ...actions) {
  colours(); state.now = clock();
  const canvas = h('canvas', { 'aria-hidden': 'true' });
  document.body.replaceChildren(h('main.welcome', {}, canvas, h('section', {}, h('img', { src: BRAND, alt: 'AnoDomino, beyond the limits' }), h('h1', {}, heading), h('p', {}, text), problem && h('p.problem', { role: 'alert' }, problem), h('div.actions', {}, actions))));
  const w = canvas.clientWidth, t = canvas.clientHeight, s = devicePixelRatio || 1, ctx = canvas.getContext('2d'); canvas.width = w * s; canvas.height = t * s; ctx.scale(s, s);
  rose(ctx, w, t, state.palette, { name: '' });
}
async function tryTo(work) {
  try { await work(); } catch (e) {
    if (e.name === 'AbortError') return;
    if (e.kind === 'password') return askPassword(e.message, work);
    await start(); document.querySelector('.welcome section p').after(h('p.problem', { role: 'alert' }, e.kind ? e.message : e.name === 'NotFoundError' ? 'The folder is no longer there. Choose it again.' : `It did not work: ${e.message}`));
  }
}
function askPassword(problem, again) {
  const field = h('input', { type: 'password', autocomplete: 'current-password', 'aria-label': 'Backup password', placeholder: 'Backup password', required: true }), keep = h('input', { type: 'checkbox' });
  const send = async e => { e.preventDefault(); const b = e.target.querySelector('button'); b.disabled = true; b.textContent = 'Opening'; state.password = await passwordKey(field.value); if (keep.checked) await memory.set('password', state.password); else await memory.remove('password'); await tryTo(again); };
  welcome({ heading: 'Your backup is locked', text: 'Type the password that you chose in AnoLife under Backup and restore.', problem }, h('form', { on: { submit: send } }, field, h('label.keep', {}, keep, h('span', {}, 'Remember it on this Mac. Only do this if nobody else uses it.')), h('button.main', {}, 'Open')), h('button.second', { on: { click: start } }, 'Back'));
  field.focus();
}
async function openFile(file) {
  state.password ||= await memory.get('password') || null; const { doc, locked } = await readBackup(file, state.password); shown.clear();
  Object.assign(state, { base: doc, locked, file: `${file.name}/${file.lastModified}`, now: clock(), linked: !!(folder.handle && await folder.fromPhone()) }); await lookForChanges(); showChanges();
}
/** What still waits: the files in the folder, and what the iPhone took over just now but this backup does not have yet. */
async function lookForChanges() {
  const files = state.linked ? await folder.waiting(state.password) : [], known = new Set(files.map(f => f.name)), before = JSON.stringify(state.waiting.map(w => w.name));
  state.waiting = [...files, ...state.waiting.filter(w => !known.has(w.name) && w.change.at > state.base.createdAt)].sort(by(w => w.name)); return JSON.stringify(state.waiting.map(w => w.name)) !== before;
}
async function openNewest() {
  state.waiting = []; await openFile(await (await folder.newest()).getFile());
  clearInterval(folder.timer); folder.timer = setInterval(refresh, 60000);
}
/** Looks for a newer backup. When something goes wrong, what is open stays open. While something is being written, nothing moves. */
async function refresh() {
  if (!state.doc || document.querySelector('dialog[open]')) return;
  const before = dayKey(state.now), minute = time(state.now); state.now = clock();
  try { if (folder.handle) { const file = await (await folder.newest()).getFile(); if (`${file.name}/${file.lastModified}` !== state.file) return await openFile(file); const linked = !!await folder.fromPhone(); if (linked !== state.linked) { state.linked = linked; render(); } if (await lookForChanges()) return showChanges(); } } catch {}
  if (dayKey(state.now) !== before || state.section === 'day' && time(state.now) !== minute && !state.query) render();
}
const clock = () => new Date();
document.addEventListener('visibilitychange', () => document.visibilityState === 'visible' && refresh());
document.fonts.ready.then(paint);
