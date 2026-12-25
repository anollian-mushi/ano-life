// Writing on the Mac. Every change becomes a small file in the folder; the iPhone checks it and takes it over.
const appleTime = (d = new Date()) => d.getTime() / 1000 - 978307200, newID = () => crypto.randomUUID().toUpperCase();
const KINDS = { task: 'Task', activity: 'Plan', note: 'Note', entry: 'Diary', expense: 'Expense', income: 'Income' };
const field = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
const at = (day, clock = '12:00') => new Date(`${day}T${clock}`);

/** The backup with everything that is still waiting, so that the page shows it at once. */
function withChanges(doc, list) {
  if (!list.length) return doc;
  const all = structuredClone(doc), add = (to, item) => { if (!to.some(x => x.id === item.id)) to.push({ ...item, waiting: true }); };
  for (const { change: c } of list) {
    if (c.task) add(all.tasks, c.task); if (c.activity) add(all.activities, c.activity); if (c.transaction) add(all.money.transactions, c.transaction); if (c.entry) add(all.diary.entries, c.entry);
    if (c.tick) { const t = all.tasks.find(x => x.id === c.tick.task); if (t && t.isCompleted !== c.tick.isDone) Object.assign(t, { isCompleted: c.tick.isDone, completedAt: c.tick.isDone ? c.at : undefined, waiting: true }); }
    if (c.note) { const n = all.mind.notes.find(x => x.id === c.note.id); if (n) Object.assign(n, c.note, { related: n.related, attachments: n.attachments, subject: n.subject, waiting: true }); else add(all.mind.notes, c.note); }
  }
  return all;
}
const canWrite = () => !!state.linked;
async function send(part, replaces = () => false) {
  if (!await folder.mayWrite()) throw new Problem('other', 'Chrome needs your permission to write into the folder.');
  const now = new Date(), change = { format: CHANGE_FORMAT, version: 1, id: newID(), at: appleTime(now), seen: state.base.createdAt, ...part }, old = state.waiting.filter(w => replaces(w.change));
  // The age of what was replaced stays: the iPhone compares with what this Mac had seen at first.
  if (old[0]) change.seen = Math.min(change.seen, old[0].change.seen);
  const name = `Change-${now.toISOString().replace(/[-:.TZ]/g, '')}-${change.id.slice(0, 8)}.json`;
  await folder.write(name, state.locked ? await lock(change, state.password) : change);
  for (const w of old) await folder.link.removeEntry(w.name).catch(() => {});
  state.waiting = [...state.waiting.filter(w => !old.includes(w)), { name, change }]; showChanges();
}
async function takeBack(item) { if (!await folder.mayWrite()) return; await folder.link.removeEntry(item.name).catch(() => {}); state.waiting = state.waiting.filter(w => w !== item); showChanges(); }
function showChanges() { state.doc = withChanges(state.base, state.waiting); render(); }
async function tickTask(t) {
  if (!canWrite()) return howToSwitchOn();
  if (state.waiting.some(w => w.change.task?.id === t.id)) return say('This task is still on its way to your iPhone. Tick it when it has arrived.');
  const before = state.waiting.find(w => w.change.tick?.task === t.id);
  // Ticking back is the same as never having ticked.
  try { if (before) await takeBack(before); else await send({ tick: { task: t.id, isDone: !t.isCompleted } }); } catch (e) { say(e.kind ? e.message : `It could not be saved: ${e.message}`); }
}
function say(text) { document.querySelector('.say')?.remove(); const s = h('div.say', { role: 'status' }, text); (document.querySelector('dialog[open]') || document.body).append(s); setTimeout(() => s.remove(), 6000); }

const whatWaits = c => c.task ? ['Task', c.task.title] : c.activity ? ['Plan', c.activity.title] : c.note ? ['Note', c.note.title] : c.entry ? ['Diary', c.entry.text.slice(0, 60)] : c.transaction ? [c.transaction.kind === 'income' ? 'Income' : 'Expense', `${figure(units(c.transaction.amount))} ${c.transaction.category}`] : [c.tick.isDone ? 'Ticked' : 'Unticked', state.base.tasks.find(t => t.id === c.tick.task)?.title || 'Task'];
function openDialog(label, ...content) {
  const d = h('dialog.write', { 'aria-label': label, on: { close: e => e.target.remove(), click: e => e.target === d && d.close() } }, h('div.write-in', {}, h('div.write-top', {}, h('h2', {}, label), button('Close', 'close', () => d.close())), content)); document.body.append(d); d.showModal(); return d;
}
function waitingDialog() {
  const list = state.waiting; if (!list.length) return; const d = openDialog('Waiting for your iPhone', h('p.quiet', {}, 'AnoLife takes these over when you open it on your iPhone. Until then you can still take them back.'), h('ul.tasks', {}, list.map(w => { const [kind, text] = whatWaits(w.change); return h('li', {}, h('div', {}, h('b', {}, text), h('small', {}, `${kind}, ${time(toDate(w.change.at))}`)), h('button.more', { on: { click: async () => { await takeBack(w); d.close(); waitingDialog(); } } }, 'Take back')); })));
}
function howToSwitchOn() {
  openDialog('Write from your Mac', h('ol.steps', {}, h('li', {}, 'On your iPhone, open AnoLife → Settings → Backup and restore → Your Mac.'), h('li', {}, 'Switch on “Write from my Mac”.'), h('li', {}, 'Come back here. It can take a minute until iCloud has brought it over.')), h('p.quiet', {}, 'This needs AnoLife 0.11.0 or newer, and a folder that was chosen here, not a single file.'));
}
function writeDialog(kind = { day: 'task', funds: 'expense', mind: 'note', diary: 'entry' }[state.section] || 'task', note) {
  if (!canWrite()) return howToSwitchOn();
  const now = new Date(), used = l => [...new Set(l.filter(Boolean))].sort(), categories = { task: used([...state.doc.tasks, ...state.doc.activities].map(x => x.category)), note: used(state.doc.mind.notes.map(x => x.category)), expense: used(state.doc.money.transactions.filter(t => t.kind === 'expense').map(t => t.category)), income: used(state.doc.money.transactions.filter(t => t.kind === 'income').map(t => t.category)) }; categories.activity = categories.task;
  const row = (label, input) => h('label.row', {}, h('span', {}, label), input), input = (name, type = 'text', more = {}) => h('input', { name, type, ...more }), nextHour = new Date(Math.ceil((+now + 1) / 3600000) * 3600000), later = new Date(+nextHour + 3600000), hours = d => `${String(d.getHours()).padStart(2, '0')}:00`, sameEvening = sameDay(now, later);
  const area = (name, rows, more = {}) => h('textarea', { name, rows, ...more }), category = k => row('Category', h('span', {}, input('category', 'text', { list: 'categories' }), h('datalist', { id: 'categories' }, categories[k].map(c => h('option', { value: c })))));
  const forms = {
    task: () => [row('What', input('title', 'text', { required: true, maxlength: 200 })), row('Day', input('day', 'date')), row('Reminder', input('remind', 'datetime-local')), category('task'), row('Repeat', h('select', { name: 'repeat' }, [['', 'Never'], ['daily', 'Every day'], ['weekly', 'Every week'], ['monthly', 'Every month'], ['yearly', 'Every year']].map(([v, t]) => h('option', { value: v }, t)))), h('label.check', {}, input('important', 'checkbox'), 'Important'), row('Notes', area('notes', 3))],
    activity: () => [row('What', input('title', 'text', { required: true, maxlength: 200 })), row('Day', input('day', 'date', { required: true, value: field(now) })), row('From', input('from', 'time', { required: true, value: sameEvening ? hours(nextHour) : '09:00' })), row('Until', input('until', 'time', { required: true, value: sameEvening ? hours(later) : '10:00' })), category('activity'), h('label.check', {}, input('important', 'checkbox'), 'Important'), row('Notes', area('notes', 3))],
    note: () => [row('Title', input('title', 'text', { required: true, maxlength: 200, value: note?.title })), category('note'), h('textarea.long', { name: 'body', 'aria-label': 'Text', rows: 13 }, note?.body || '')],
    entry: () => [h('textarea.long', { name: 'text', 'aria-label': 'What happened?', placeholder: 'One line is enough', rows: 9, required: true }), h('fieldset.moods', {}, h('legend', {}, 'How was it?'), [['1', '😞', 'Hard'], ['2', '😕', 'Low'], ['3', '😐', 'Okay'], ['4', '🙂', 'Good'], ['5', '😄', 'Great']].map(([v, face, name]) => h('label', { title: name }, input('mood', 'radio', { value: v, 'aria-label': name }), h('span', {}, face)))), row('When', input('when', 'datetime-local', { required: true, value: `${field(now)}T${time(now)}`, max: `${field(now)}T${time(now)}` }))],
    expense: () => [row('Amount', input('amount', 'text', { required: true, inputmode: 'decimal', autocomplete: 'off' })), row('Currency', h('select', { name: 'currency' }, currencies(state.doc).map(c => h('option', {}, c)))), category('expense'), row('For what', input('notes')), row('Day', input('day', 'date', { required: true, value: field(now), max: field(now) }))],
  }; forms.income = () => { const l = forms.expense(); l[2] = category('income'); return l; };
  const problem = h('p.problem', { role: 'alert', hidden: true }), form = h('form', { on: { submit: async e => {
    e.preventDefault(); const f = Object.fromEntries(new FormData(form)), save = form.querySelector('.save'), text = v => (v || '').trim(), stamp = appleTime();
    try {
      const change = {
        task: () => { const day = f.day ? at(f.day) : f.repeat ? at(field(now)) : null; return { task: { id: newID(), title: text(f.title), notes: text(f.notes), priority: f.important ? 2 : 1, isCompleted: false, category: text(f.category), createdAt: stamp, updatedAt: stamp, ...(day ? { dueDate: appleTime(day) } : {}), ...(f.remind ? { reminderAt: appleTime(new Date(f.remind)) } : {}), ...(f.repeat ? { recurrence: `${f.repeat}/1${/month|year/.test(f.repeat) ? `/${day.getDate()}` : ''}` } : {}) } }; },
        activity: () => { const s = at(f.day, f.from), u = at(f.day, f.until); if (u < s) u.setDate(u.getDate() + 1); return { activity: { id: newID(), title: text(f.title), notes: text(f.notes), category: text(f.category), priority: f.important ? 2 : 1, start: appleTime(s), end: appleTime(u), isCompleted: false, createdAt: stamp, updatedAt: stamp } }; },
        note: () => ({ note: { id: note?.id || newID(), title: text(f.title), body: f.body, category: text(f.category), tags: note?.tags || '', isFavourite: !!note?.isFavourite, createdAt: note?.createdAt ?? stamp, updatedAt: stamp, related: [], attachments: [] } }),
        entry: () => { if (!text(f.text)) throw new Problem('other', 'Write something first.'); return { entry: { id: newID(), date: appleTime(new Date(f.when)), text: text(f.text), prompt: '', isFavourite: false, media: [], ...(f.mood ? { mood: Number(f.mood) } : {}) } }; },
        expense: () => ({ transaction: { id: newID(), kind, amount: exactAmount(f.amount, f.currency), currency: f.currency, category: text(f.category), notes: text(f.notes), date: appleTime(f.day === field(now) ? now : at(f.day)), createdAt: stamp } }),
      }; change.income = change.expense; const part = change[kind]();
      save.disabled = true; await send(part, c => !!note && c.note?.id === note.id); dialog.close(); say(`Saved. ${KINDS[kind]} waits for your iPhone.`);
    } catch (x) { save.disabled = false; problem.hidden = false; problem.textContent = x.kind ? x.message : `It could not be saved: ${x.message}`; }
  } } }, forms[kind](), problem, h('div.write-end', {}, h('button.save', {}, note ? 'Save changes' : 'Save')));
  const dialog = openDialog(note ? 'Change this note' : 'New', note ? null : chips('Kind', Object.entries(KINDS), kind, k => { dialog.close(); writeDialog(k); }), form); form.querySelector('input,textarea').focus();
  if (note) form.elements.category.value = note.category || '';
}
/** "12,500" and "12 500.50" are what people type; the app wants 12500 and 12500.5. */
function exactAmount(text, code) {
  let t = text.replace(/[\s']/g, ''); if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(t)) t = t.replace(/,/g, ''); else if (/^\d+,\d{1,2}$/.test(t)) t = t.replace(',', '.');
  const m = t.match(/^(\d{1,12})(?:\.(\d+))?$/); if (!m || !Number(t)) throw new Problem('other', 'Write the amount in digits, such as 12500.');
  const rest = (m[2] || '').replace(/0+$/, ''); if (rest.length > decimals(code)) throw new Problem('other', `${code} has ${decimals(code) || 'no'} decimals.`);
  return m[1].replace(/^0+(?=\d)/, '') + (rest ? `.${rest}` : '');
}
