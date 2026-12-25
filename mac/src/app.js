// Makes elements. Text is always set as text, never as HTML, so nothing in a backup can run.
function h(tag, props = {}, ...children) {
  const [name, ...classes] = tag.split('.'), el = document.createElement(name || 'div');
  if (classes.length) el.className = classes.join(' ');
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k === 'on') for (const [e, f] of Object.entries(v)) el.addEventListener(e, f);
    else if (k === 'style') for (const [a, b] of Object.entries(v)) el.style.setProperty(a, b);
    else el.setAttribute(k, v === true ? '' : v);
  }
  el.append(...children.flat(9).filter(c => c != null && c !== false).map(c => c instanceof Node ? c : String(c)));
  return el;
}
const ICONS = {
  home: 'M4 11 12 4l8 7M6 10v10h12V10M10 20v-6h4v6', day: 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.4 1.4M17.6 17.6 19 19M5 19l1.4-1.4M17.6 6.4 19 5', funds: 'M3 6h18v12H3zM3 10h18M7 15h3',
  mind: 'M8 8h12v12H8zM4 16V4h12', cinema: 'M4 10h16v10H4zM4 10l-.8-3.2L19.4 3l.8 3.2zM8.5 5.6l2.6 3.2M13.4 4.4l2.6 3.2', diary: 'M6 3h12v18H6a2 2 0 0 1 0-4h12M6 3a2 2 0 0 0-2 2v14', faith: 'M12 3c4 4 6 7 6 11v7H6v-7c0-4 2-7 6-11M12 3v18M6 14h12',
  search: 'M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13M15.5 15.5 21 21', check: 'M5 12.5 10 17 19 7', heart: 'M12 20S4 15 4 9.3A4.3 4.3 0 0 1 12 7a4.3 4.3 0 0 1 8 2.3C20 15 12 20 12 20', arrowIn: 'M17 7 7 17M7 9v8h8', arrowOut: 'M7 17 17 7M9 7h8v8', pin: 'M12 21s7-6 7-11a7 7 0 0 0-14 0c0 5 7 11 7 11M12 8a2 2 0 1 0 0 4 2 2 0 0 0 0-4',
};
function icon(name, size = 20) {
  const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: size, height: size, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': true })) s.setAttribute(k, v);
  p.setAttribute('d', ICONS[name]); s.append(p); return s;
}
const SECTIONS = [['home', 'Home'], ['day', 'AnoDay'], ['funds', 'AnoFunds'], ['mind', 'AnoMind'], ['cinema', 'AnoCinema'], ['diary', 'AnoDiary'], ['faith', 'AnoFaith']];
const state = { doc: null, section: 'home', now: new Date(), palette: null, dark: false, note: null };
const MOODS = ['', '😞', '😕', '😐', '🙂', '😄'];

const hero = (section, height, ...content) => h('header.hero', { style: { height: `${height}px` } }, h('canvas', { 'data-art': section, 'aria-hidden': 'true' }), h('div.hero-in', {}, content));
const title = (text, extra) => h('div.title', {}, h('h2', {}, text), extra);
const bar = (share, over) => h('div.bar', {}, h('i', { class: over ? 'over' : null, style: { width: `${Math.min(100, Math.max(0, share * 100))}%` } }));
const poster = (m, kind = 'poster') => h(`div.${kind}`, { style: { '--tint': `var(--glass${Math.abs(m.tmdbID) % 6})` } }, h('span', {}, m.title));
const tick = done => h('span.tick', { class: 'tick' + (done ? ' done' : '') }, done ? icon('check', 13) : null);

function dayItems(doc, day) {
  const acts = doc.activities.filter(a => sameDay(toDate(a.start), day)).map(a => ({ title: a.title, at: toDate(a.start), end: toDate(a.end), done: a.isCompleted, important: a.priority === 2, note: a.category }));
  const tasks = doc.tasks.filter(t => sameDay(toDate(t.dueDate), day)).map(t => { const r = toDate(t.reminderAt); return { title: t.title, at: sameDay(r, day) ? r : null, done: t.isCompleted, important: t.priority === 2, note: 'Task' }; });
  return [...acts, ...tasks].sort((a, b) => (a.at || Infinity) - (b.at || Infinity));
}

const VIEWS = {
  home({ doc, now }) {
    const quote = quoteOfTheDay(now), r = moneyReport(doc, doc.settings.currency || 'TZS', now), code = doc.settings.currency || 'TZS', items = dayItems(doc, now);
    const hour = now.getHours(), hello = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';
    const today = 1 << now.getDay(), practices = doc.faith.practices.filter(p => p.weekdays & today), entry = [...doc.diary.entries].sort((a, b) => b.date - a.date)[0];
    const going = doc.cinema.movies.filter(m => m.tmdbID < 0 && (m.episodes || []).length && !m.isFinished && !m.isPaused), due = doc.mind.cards.filter(c => toDate(c.dueAt) <= now), left = items.filter(i => !i.done).length;
    const last = r.months.at(-1);
    return [hero('home', 430, h('div.hello', {}, h('b', {}, `${hello}, ${doc.settings.displayName || 'friend'}`), h('span', {}, fmt(now, { weekday: 'long', day: 'numeric', month: 'long' }))),
        h('blockquote', {}, quote[0]), h('cite', {}, quote[1]),
        h('div.pills', {}, practices.map(p => { const done = p.doneDays.some(d => sameDay(toDate(d), now)); return h('span.pill' + (done ? '.on' : ''), {}, done ? icon('check', 15) : h('i.ring'), p.title); }))),
      h('div.home', {},
        h('section.today', {}, title(left ? `${left} left today` : 'All done today'), h('div.line', {}, items.map(i => h('div.item' + (i.done ? '.done' : '') + (i.important ? '.important' : ''), {}, h('time', {}, i.at ? time(i.at) : ''), h('div.slab', { style: { '--h': i.end ? `${Math.min(110, 46 + (i.end - i.at) / 60000 * .32)}px` : '46px' } }, h('b', {}, i.title), h('small', {}, i.end ? `${i.note} until ${time(i.end)}` : i.note)))))),
        h('div.side', {},
          h('section.tile.gold', { on: { click: () => go('funds') } }, h('small', {}, 'You have'), h('strong', {}, figure(r.balance)), h('small', {}, code), h('div.two', {}, h('span', {}, icon('arrowIn', 15), figure(last.income)), h('span', {}, icon('arrowOut', 15), figure(last.spent)))),
          h('section.tile.sunset', { on: { click: () => go('diary') } }, h('q', {}, entry ? entry.text : 'One line is enough.'), h('small', {}, entry ? fmt(toDate(entry.date), { weekday: 'long', hour: '2-digit', minute: '2-digit' }) : '')),
          h('section.tile.teal', { on: { click: () => go('mind') } }, h('div.stack', {}, h('i'), h('i'), h('b', {}, due[0]?.front || 'All cards known')), h('small', {}, `${due.length} cards today`)),
          h('section.tile.night', { on: { click: () => go('cinema') } }, h('div.going', {}, going.slice(0, 2).map(m => h('div', {}, poster(m), h('div', {}, h('b', {}, m.title), h('small', {}, nextEpisode(m)))))), h('small.head', {}, 'Continue watching'))))];
  },
  day({ doc, now }) {
    const monday = addDays(startOfDay(now), -((now.getDay() + 6) % 7)), week = [...Array(7)].map((_, i) => addDays(monday, i)), from = 6, to = 23, px = 44;
    const open = doc.tasks.filter(t => !t.isCompleted).sort((a, b) => (a.dueDate ?? Infinity) - (b.dueDate ?? Infinity));
    return [hero('day', 250, h('h1', {}, fmt(now, { weekday: 'long' })), h('p', {}, `${dayItems(doc, now).filter(i => !i.done).length} things left today, ${fmt(now, { day: 'numeric', month: 'long' })}`)),
      h('div.week', {}, h('section.grid', { style: { '--px': `${px}px` } }, h('div.corner'), week.map(d => h('div.dayname' + (sameDay(d, now) ? '.now' : ''), {}, h('span', {}, fmt(d, { weekday: 'short' })), h('b', {}, d.getDate()))),
          h('div.hours', {}, [...Array(to - from)].map((_, i) => h('span', {}, `${i + from}:00`))),
          week.map(d => h('div.col' + (sameDay(d, now) ? '.now' : ''), { style: { height: `${(to - from) * px}px` } }, doc.activities.filter(a => sameDay(toDate(a.start), d)).map(a => { const s = toDate(a.start), e = toDate(a.end); return h('div.block' + (a.isCompleted ? '.done' : '') + (a.priority === 2 ? '.important' : ''), { style: { top: `${(minutesOf(s) / 60 - from) * px}px`, height: `${Math.max(24, (e - s) / 3600000 * px - 3)}px` } }, h('b', {}, a.title), (e - s) / 60000 >= 75 ? h('small', {}, time(s)) : null); }),
            sameDay(d, now) && h('div.nowline', { style: { top: `${(minutesOf(now) / 60 - from) * px}px` } })))),
        h('aside', {}, title('Tasks'), h('ul.tasks', {}, open.map(t => { const d = toDate(t.dueDate), late = d && startOfDay(d) < startOfDay(now); return h('li', {}, tick(false), h('div', {}, h('b', {}, t.title), d && h('small', { class: late ? 'late' : null }, sameDay(d, now) ? 'Today' : fmt(d, { weekday: 'short', day: 'numeric', month: 'short' })))); })),
          title('Goals'), doc.goals.map(g => { const done = g.milestones.filter(m => m.completedAt).length; return h('div.goal', {}, h('b', {}, g.title), bar(done / g.milestones.length), h('small', {}, `${done} of ${g.milestones.length}, until ${fmt(toDate(g.targetDate), { day: 'numeric', month: 'long' })}`)); })))];
  },
  funds({ doc, now }) {
    const code = doc.settings.currency || 'TZS', r = moneyReport(doc, code, now), top = Math.max(...r.months.flatMap(m => [m.income, m.spent]), 1), month = r.months.at(-1), biggest = r.categories[0]?.[1] || 1;
    return [hero('funds', 330, h('div.balance', {}, h('div', {}, h('p', {}, 'You have'), h('h1', {}, (r.balance < 0 ? '−' : '') + figure(r.balance)), h('b', {}, code)),
          h('figure.chart', { role: 'img', 'aria-label': 'Income and spending of the last six months' }, r.months.map(m => h('div', {}, h('span', {}, h('i', { style: { height: `${m.income / top * 100}%` } }), h('i.out', { style: { height: `${m.spent / top * 100}%` } })), h('small', {}, fmt(m.month, { month: 'short' })))), h('figcaption', {}, h('span', {}, h('i'), 'came in'), h('span', {}, h('i.out'), 'went out'))))),
      h('div.funds', {}, h('section', {}, title('Where it went', h('small', {}, `${money(month.spent, code)} in ${fmt(now, { month: 'long' })}`)), r.categories.map(([name, amount]) => { const b = doc.money.budgets.find(x => x.category === name && x.currency === code), limit = b && units(b.amount); return h('div.spend', {}, h('div', {}, h('b', {}, name), h('span', {}, figure(amount), limit ? h('small', {}, ` of ${figure(limit)}`) : null)), bar(limit ? amount / limit : amount / biggest, limit && amount > limit)); }),
          doc.money.savings.map(s => { const has = sum(s.contributions, c => units(c.amount)); return h('div.saving', {}, h('div', {}, h('small', {}, 'Saving for'), h('b', {}, s.title)), h('strong', {}, `${Math.round(has / units(s.target) * 100)}%`), bar(has / units(s.target)), h('small', {}, `${figure(has)} of ${figure(units(s.target))}`)); }),
          doc.money.loans.filter(l => !l.settledAt).map(l => { const left = units(l.amount) - sum(l.repayments, x => units(x.amount)); return h('div.loan', {}, h('div', {}, h('b', {}, l.direction === 'lent' ? `${l.person} owes you` : `You owe ${l.person}`), h('small', {}, l.dueAt ? `Until ${fmt(toDate(l.dueAt), { day: 'numeric', month: 'long' })}` : '')), h('strong', {}, figure(left))); })),
        h('section', {}, title('Transactions'), h('table', {}, h('tbody', {}, r.recent.slice(0, 11).map(t => h('tr', {}, h('td', {}, fmt(toDate(t.date), { day: 'numeric', month: 'short' })), h('td', {}, h('b', {}, t.notes || t.category), t.notes ? h('small', {}, t.category) : null), h('td.' + (t.kind === 'expense' ? 'out' : 'in'), {}, `${t.kind === 'expense' ? '−' : '+'}${figure(units(t.amount))}`)))))))];
  },
  mind({ doc, now }) {
    const due = doc.mind.cards.filter(c => toDate(c.dueAt) <= now), notes = [...doc.mind.notes].sort((a, b) => b.updatedAt - a.updatedAt), chosen = notes.find(n => n.id === state.note) || notes[0];
    return [hero('mind', 270, h('div.cards', {}, h('div', {}, h('h1', {}, 'AnoMind'), h('p', {}, due.length === 1 ? '1 card is waiting' : `${due.length} cards are waiting`)), h('div.stack.big', {}, h('i'), h('i'), h('b', {}, due[0]?.front || 'All cards known')))),
      h('div.notes', {}, h('nav', { 'aria-label': 'Notes' }, title('Notes'), notes.map(n => h('button' + (n === chosen ? '.on' : ''), { on: { click: () => { state.note = n.id; render(); } } }, h('b', {}, n.title), h('small', {}, [n.category, fmt(toDate(n.updatedAt), { day: 'numeric', month: 'short' })].filter(Boolean).join(', '))))), chosen && h('article', {}, h('h2', {}, chosen.title), h('small', {}, `Changed ${fmt(toDate(chosen.updatedAt), { weekday: 'long', day: 'numeric', month: 'long' })}`), chosen.body.split(/\n+/).map(x => h('p', {}, x))))];
  },
  cinema({ doc, now }) {
    const all = doc.cinema.movies, going = all.filter(m => m.tmdbID < 0 && (m.episodes || []).length && !m.isFinished && !m.isPaused), waiting = all.filter(m => m.isWatchlisted), seen = all.filter(m => m.viewings.length || m.isFinished).sort((a, b) => (b.stars || 0) - (a.stars || 0));
    const top = waiting[0], night = doc.cinema.nights.find(n => toDate(n.date) > now);
    return [hero('cinema', 430, h('div.feature', {}, h('p', {}, 'Waiting on your watchlist'), h('h1', {}, top?.title || 'What shall we watch?'), h('p', {}, top?.year || ''), night && h('div.ticket', {}, h('div', {}, h('b', {}, night.title), h('small', {}, fmt(toDate(night.date), { weekday: 'long', hour: '2-digit', minute: '2-digit' }))), icon('cinema', 24)))),
      h('div.cinema', {}, going.length ? [title('Continue watching'), h('div.wide', {}, going.map(m => h('div.go', {}, poster(m), h('div', {}, h('b', {}, m.title), h('span', {}, nextEpisode(m)), h('small', {}, `${m.episodes.length} ${m.episodes.length === 1 ? 'episode' : 'episodes'} seen`)))))] : null,
        title('Your watchlist'), h('div.shelf', {}, waiting.map(m => h('div', {}, poster(m), h('b', {}, m.title), h('small', {}, m.year)))),
        title('Watched'), h('div.shelf', {}, seen.map(m => h('div', {}, poster(m), h('b', {}, m.title), h('small.stars', {}, '★'.repeat(m.stars || 0), h('i', {}, '★'.repeat(5 - (m.stars || 0))))))))];
  },
  diary({ doc, now }) {
    const entries = [...doc.diary.entries].sort((a, b) => b.date - a.date), first = new Date(now.getFullYear(), now.getMonth(), 1), blanks = (first.getDay() + 6) % 7, count = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
    return [hero('diary', 280, h('blockquote', {}, 'What needs your patience at the moment?'), h('p', {}, 'The question of today')),
      h('div.diary', {}, h('section', {}, entries.map(e => h('article' + (e.isFavourite ? '.fav' : ''), {}, h('div.when', {}, h('b', {}, toDate(e.date).getDate()), h('small', {}, fmt(toDate(e.date), { weekday: 'long' }))), h('div', {}, e.prompt && h('q', {}, e.prompt), h('p', {}, e.text), h('small', {}, [MOODS[e.mood || 0], time(toDate(e.date))].filter(Boolean).join('  '), e.place && [icon('pin', 13), e.place.name]))))),
        h('aside', {}, title(fmt(now, { month: 'long', year: 'numeric' })), h('div.month', {}, ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map(x => h('small', {}, x)), [...Array(blanks)].map(() => h('i')), [...Array(count)].map((_, i) => { const d = new Date(now.getFullYear(), now.getMonth(), i + 1), e = entries.find(x => sameDay(toDate(x.date), d)); return h('span', { class: [e && 'has', sameDay(d, now) && 'now'].filter(Boolean).join(' ') || null }, i + 1); })), h('p.quiet', {}, `${entries.length} moments kept`)))];
  },
  faith({ doc, now }) {
    const verse = quoteOfTheDay(now, SCRIPTURE), p = state.palette;
    return [hero('faith', 430, h('blockquote', {}, verse[0]), h('cite', {}, verse[1])), h('div.faith', {}, h('section', {}, title('My practices'), doc.faith.practices.map(x => h('div.practice', {}, h('b', {}, x.title), h('small', {}, x.weekdays === 127 ? 'Every day' : 'Some days'), h('div.windows', {}, [-6, -5, -4, -3, -2, -1, 0].map((n, i) => { const d = addDays(now, n), done = x.doneDays.some(v => sameDay(toDate(v), d)); return h('span', {}, h('i', { style: { background: done ? hex(p.glass[[1, 4, 5, 8, 2, 6, 10][i]]) : null } }), h('small', {}, fmt(d, { weekday: 'narrow' }))); }))))),
      h('section', {}, title('Intentions'), doc.faith.entries.filter(e => e.kind === 'intention' && !e.completedAt).map(e => h('div.intention', {}, e.title))))];
  },
};
const nextEpisode = m => { const last = [...(m.episodes || [])].sort((a, b) => a.season - b.season || a.number - b.number).at(-1); return last ? `After season ${last.season}, episode ${last.number}` : ''; };
function quoteOfTheDay(now, list = QUOTES) {
  const day = Math.round((startOfDay(now) - new Date(2026, 0, 1)) / 86400000); return list[((day % list.length) + list.length) % list.length];
}

function go(section) { state.section = section; render(); document.querySelector('main').scrollTop = 0; }
function render() {
  const p = state.palette = adapted(state.doc.settings.palette, state.dark), root = document.documentElement, s = state.section, inDark = p.dark || s === 'cinema';
  root.dataset.dark = inDark; root.dataset.section = s;
  const set = (k, v) => root.style.setProperty(k, v);
  const names = ['home', 'day', 'funds', 'mind', 'cinema', 'faith', 'diary']; names.forEach(n => set(`--${n}`, hex(p.accent[n])));
  set('--accent', hex(s === 'cinema' ? mix(p.fill.cinema, 0xFFFFFF, .5) : p.accent[s])); set('--pill', hex(s === 'funds' ? p.gold : mix(p.fill[s], 0xFFFFFF, .12))); set('--pilltext', s === 'funds' ? hex(NAVY) : '#fff');
  set('--gold', hex(p.gold)); set('--ink', hex(p.ink)); set('--fundsbg', hex(p.funds[0])); set('--fundsband', hex(p.funds[1])); set('--mindbg', hex(p.mind[0])); set('--diary0', hex(p.diary[0])); set('--diary1', hex(p.diary[1])); set('--diary2', hex(p.diary[2])); set('--cinema1', hex(p.cinema[1])); set('--cinema2', hex(p.cinema[2])); set('--day0', hex(p.day[0])); set('--day1', hex(p.day[1]));
  for (let i = 0; i < 6; i++) set(`--glass${i}`, hex(p.glass[i]));
  set('--page', s === 'cinema' ? hex(p.cinema[2]) : p.dark ? hex(NIGHT) : s === 'mind' ? hex(mix(p.mind[1], 0xFFFFFF, .91)) : s === 'diary' ? hex(mix(p.diary[1], 0xFFFFFF, .94)) : '#f6f5fc');
  const content = VIEWS[s](state);
  document.body.replaceChildren(h('nav.sidebar', { 'aria-label': 'Sections' }, h('img', { src: BRAND, alt: 'AnoDomino' }), h('label.find', {}, icon('search', 17), h('input', { type: 'search', placeholder: 'Search everything', 'aria-label': 'Search everything' })),
      SECTIONS.map(([id, name]) => h('button' + (id === s ? '.on' : ''), { 'aria-current': id === s ? 'page' : null, on: { click: () => go(id) } }, icon(id), name)),
      h('div.fresh', {}, h('b', {}, 'From your iPhone'), h('span', {}, `Backup of ${fmt(toDate(state.doc.createdAt), { weekday: 'long', hour: '2-digit', minute: '2-digit' })}`))),
    h('main', { class: `s-${s}` }, content));
  paint();
}
function paint() { document.querySelectorAll('canvas[data-art]').forEach(c => paintHero(c, c.dataset.art, state.palette, { now: state.now, name: state.doc.settings.displayName || '' })); }
window.addEventListener('resize', paint);

const query = new URLSearchParams(location.search);
state.now = query.has('now') ? new Date(query.get('now')) : new Date();
state.doc = demoDocument(state.now); state.section = query.get('s') || 'home'; state.dark = query.has('dark'); if (query.has('p')) state.doc.settings.palette = query.get('p');
document.fonts.ready.then(render); render();
