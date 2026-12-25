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
  search: 'M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13M15.5 15.5 21 21', check: 'M5 12.5 10 17 19 7', arrowIn: 'M17 7 7 17M7 9v8h8', arrowOut: 'M7 17 17 7M9 7h8v8', pin: 'M12 21s7-6 7-11a7 7 0 0 0-14 0c0 5 7 11 7 11M12 8a2 2 0 1 0 0 4 2 2 0 0 0 0-4',
  plus: 'M12 5v14M5 12h14', pen: 'M4 20l1-4L16 5l3 3L8 19zM14 7l3 3', cloud: 'M7 18h10a4 4 0 0 0 .5-8A6 6 0 0 0 6 11a3.500 3.500 0 0 0 1 7', left: 'M15 5l-7 7 7 7', right: 'M9 5l7 7-7 7', close: 'M6 6l12 12M18 6 6 18', folder: 'M3 6h6l2 2h10v11H3z', clip: 'M20 11l-8.5 8.5a5 5 0 0 1-7-7L13 4a3.4 3.4 0 0 1 4.8 4.8L9.500 17a1.700 1.700 0 0 1-2.400-2.400L14.500 7', heart: 'M12 20C6 16 4 13 4 9.500A4 4 0 0 1 12 8a4 4 0 0 1 8 1.500C20 13 18 16 12 20',
};
function icon(name, size = 20) {
  const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: size, height: size, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': true })) s.setAttribute(k, v);
  p.setAttribute('d', ICONS[name]); s.append(p); return s;
}
const SECTIONS = [['home', 'Home'], ['day', 'AnoDay'], ['funds', 'AnoFunds'], ['mind', 'AnoMind'], ['cinema', 'AnoCinema'], ['diary', 'AnoDiary'], ['faith', 'AnoFaith']];
const state = { doc: null, section: 'home', now: new Date(), palette: null, query: '', file: '', password: null, tab: 'notes', limit: 60, waiting: [], base: null, linked: false, locked: false };
const set = change => { Object.assign(state, change); render(); };

const hero = (section, height, ...content) => h('header.hero', { style: { '--least': `${height}px` } }, h('canvas', { 'data-art': section, 'aria-hidden': 'true' }), h('div.hero-in', {}, content));
const title = (text, extra) => h('div.title', {}, h('h2', {}, text), extra);
const quiet = text => h('p.quiet', {}, text);
const bar = (share, over) => h('div.bar', { 'aria-hidden': 'true' }, h('i', { class: over ? 'over' : null, style: { width: `${Math.min(100, Math.max(0, share * 100))}%` } }));
const cloud = () => { const s = icon('cloud', 15), w = h('span.cloud', { title: 'Waiting for your iPhone' }, s, h('span.hidden', {}, ' waiting for your iPhone')); return w; };
const poster = m => h('div.poster', { style: { '--tint': `var(--glass${Math.abs(m.tmdbID) % 6})` } }, h('span', {}, m.title));
const button = (label, name, run) => h('button.round', { 'aria-label': label, title: label, on: { click: run } }, icon(name, 18));
const chips = (label, options, chosen, choose) => h('div.chips', { role: 'group', 'aria-label': label }, options.map(([id, text]) => h('button', { 'aria-pressed': String(id === chosen), on: { click: () => choose(id) } }, text)));
const stepper = (text, back, on) => h('div.stepper', {}, button('Earlier', 'left', back), h('b', {}, text), button('Later', 'right', on));
const more = (list, size) => list.length > size && h('button.more', { on: { click: () => set({ limit: state.limit + 200 }) } }, `Show more, ${list.length - size} left`);
const paragraphs = text => text.split(/\n+/).filter(Boolean).map(x => h('p', {}, x));
const stars = n => h('span.stars', { role: 'img', 'aria-label': `${n} of 5 stars` }, '★'.repeat(n), h('i', {}, '★'.repeat(5 - n)));

const VIEWS = {
  home({ doc, now }) {
    const quote = quoteOfTheDay(now, QUOTES, doc.settings.hiddenQuotes), code = doc.settings.currency || 'TZS', r = moneyReport(doc, code, now), items = dayItems(doc, now), hour = now.getHours(), name = doc.settings.displayName;
    const hello = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening', practices = doc.faith.practices.filter(p => p.weekdays >> now.getDay() & 1), entry = [...doc.diary.entries].sort(by(e => e.date, true))[0];
    const going = doc.cinema.movies.filter(isGoingOn).sort(by(lastSeen, true)), due = dueCards(doc, now), left = items.filter(i => !i.done).length, last = r.months.at(-1), late = doc.tasks.filter(t => !t.isCompleted && t.dueDate != null && startOfDay(toDate(t.dueDate)) < startOfDay(now));
    return [hero('home', 430, h('div.hello', {}, h('b', {}, name ? `${hello}, ${name}` : hello), h('span', {}, longDay(now))), h('blockquote', { class: quote[0].length > 150 ? 'long' : null }, quote[0]), h('cite', {}, quote[1]),
        h('div.pills', {}, practices.map(p => { const done = p.doneDays.some(d => sameDay(toDate(d), now)); return h('span.pill' + (done ? '.on' : ''), {}, done ? icon('check', 15) : h('i.ring'), p.title); }))),
      h('div.home', {},
        h('section.today', {}, title(items.length ? left ? `${left} left today` : 'All done today' : 'Nothing planned today'), late.length ? h('p.late', {}, `${plural(late.length, 'task')} overdue`) : null,
          items.map(i => h('div.item' + (i.done ? '.done' : '') + (i.important ? '.important' : ''), {}, h('time', {}, i.at ? time(i.at) : ''), h('div.slab', { style: { '--h': i.end ? `${Math.min(110, 46 + (i.end - i.at) / 60000 * .32)}px` : '46px' } }, h('b', {}, i.title), h('small', {}, i.end ? [i.note, `until ${time(i.end)}`].filter(Boolean).join(' ') : i.note))))),
        h('div.side', {},
          h('button.tile.gold', { on: { click: () => go('funds') } }, h('small', {}, 'You have'), h('strong', {}, signed(r.balance)), h('small', {}, code), h('span.two', {}, h('span', {}, icon('arrowIn', 15), figure(last.income)), h('span', {}, icon('arrowOut', 15), figure(last.spent)))),
          h('button.tile.sunset', { on: { click: () => go('diary') } }, // Never what was written: others may see this page.
            h('q', {}, entry ? sameDay(toDate(entry.date), now) ? 'Today is kept.' : 'One line is enough.' : 'Your diary is waiting.'), h('small', {}, entry ? `${plural(doc.diary.entries.length, 'moment')}, the last on ${longDay(toDate(entry.date))}` : 'Write the first entry on your iPhone')),
          h('button.tile.teal', { on: { click: () => go('mind', { tab: 'cards' }) } }, h('span.stack', {}, h('i'), h('i'), h('b', {}, due[0]?.front || 'Nothing to review')), h('small', {}, `${plural(due.length, 'card')} today`)),
          h('button.tile.night', { on: { click: () => go('cinema') } }, h('span.going', {}, going.length ? going.slice(0, 2).map(m => h('span', {}, poster(m), h('span', {}, h('b', {}, m.title), h('small', {}, nextEpisode(m))))) : h('b', {}, 'What shall we watch?')), h('small.head', {}, going.length ? 'Continue watching' : `${doc.cinema.movies.filter(m => m.isWatchlisted).length} on your watchlist`))))];
  },
  day({ doc, now }) {
    const chosen = state.week || now, monday = addDays(startOfDay(chosen), -((chosen.getDay() + 6) % 7)), week = [...Array(7)].map((_, i) => addDays(monday, i)), px = 44;
    const blocks = week.map(d => { const from = +d, to = +addDays(d, 1); return doc.activities.map(a => ({ a, s: Math.max(from, +toDate(a.start)), e: Math.min(to, +toDate(a.end)) })).filter(b => b.s < to && b.e > from).map(b => ({ ...b, s: (b.s - from) / 3600000, e: (b.e - from) / 3600000 })).sort(by(b => b.s)); });
    const first = Math.min(6, ...blocks.flat().map(b => Math.floor(b.s))), last = Math.max(23, ...blocks.flat().map(b => Math.ceil(b.e))), open = doc.tasks.filter(t => !t.isCompleted).sort(by(t => t.dueDate ?? Infinity)), done = doc.tasks.filter(t => t.isCompleted).sort(by(t => t.completedAt || 0, true));
    // Things at the same time stand side by side.
    for (const l of blocks) { let group = [], until = -1; const close = () => group.forEach(b => b.of = Math.max(...group.map(x => x.at)) + 1); for (const b of l) { if (b.s >= until) { close(); group = []; } b.at = 0; while (group.some(g => g.at === b.at && g.e > b.s)) b.at++; group.push(b); until = Math.max(until, b.e); } close(); }
    const taskRow = t => { const d = toDate(t.dueDate), over = d && !t.isCompleted && startOfDay(d) < startOfDay(now); return h('li', {}, h('button.tick' + (t.isCompleted ? '.done' : ''), { 'aria-label': `Mark ${t.title} as ${t.isCompleted ? 'not done' : 'done'}`, on: { click: () => tickTask(t) } }, t.isCompleted ? icon('check', 13) : null), h('div', {}, h('b', {}, t.title, t.waiting ? cloud() : null), t.notes ? h('span.notes-line', {}, t.notes) : null, h('small', { class: over ? 'late' : null }, [d && (sameDay(d, now) ? 'Today' : fmt(d, { weekday: 'short', day: 'numeric', month: 'short' })), t.priority === 2 && 'important', repeats(t.recurrence), t.category].filter(Boolean).join(', ')))); };
    const here = week.some(d => sameDay(d, now)), tasksOf = d => doc.tasks.filter(t => sameDay(toDate(t.dueDate), d));
    return [hero('day', 250, h('h1', {}, fmt(now, { weekday: 'long' })), h('p', {}, `${plural(dayItems(doc, now).filter(i => !i.done).length, 'thing')} left today, ${fmt(now, { day: 'numeric', month: 'long' })}`)),
      h('div.week', {}, h('div', {}, h('div.toolbar', {}, stepper(`${shortDay(week[0])} – ${shortDay(week[6])}`, () => set({ week: addDays(monday, -7) }), () => set({ week: addDays(monday, 7) })), !here && h('button.more', { on: { click: () => set({ week: null }) } }, 'This week')),
          h('section.grid', { style: { '--px': `${px}px` } }, h('div.corner'), week.map(d => h('div.dayname' + (sameDay(d, now) ? '.now' : ''), {}, h('span', {}, fmt(d, { weekday: 'short' })), h('b', {}, d.getDate()))),
            h('div.corner'), week.map(d => h('div.duelist', {}, tasksOf(d).slice(0, 3).map(t => h('span', { class: t.isCompleted ? 'done' : null, title: t.title }, t.title)), tasksOf(d).length > 3 ? h('small', {}, `and ${tasksOf(d).length - 3} more`) : null)),
            h('div.hours', {}, [...Array(last - first)].map((_, i) => h('span', {}, `${i + first}:00`))),
            week.map((d, i) => h('div.col' + (sameDay(d, now) ? '.now' : ''), { style: { height: `${(last - first) * px}px` } }, blocks[i].map(b => h('div.block' + (b.a.isCompleted || +toDate(b.a.end) < now ? '.done' : '') + (b.a.priority === 2 ? '.important' : ''), { title: [b.a.title, `${time(toDate(b.a.start))} to ${time(toDate(b.a.end))}`, b.a.notes].filter(Boolean).join('\n'),
                style: { top: `${(b.s - first) * px}px`, height: `${Math.max(24, (b.e - b.s) * px - 3)}px`, left: `calc(${b.at / b.of * 100}% + 2px)`, width: `calc(${100 / b.of}% - 4px)` } }, h('b', {}, b.a.title, b.a.waiting ? cloud() : null), b.e - b.s >= 1.25 ? h('small', {}, time(toDate(b.a.start))) : null)),
              sameDay(d, now) && h('div.nowline', { style: { top: `${(minutesOf(now) / 60 - first) * px}px` } }))))),
        h('aside', {}, title('Tasks'), open.length ? h('ul.tasks', {}, open.map(taskRow)) : quiet('Nothing pending.'), done.length ? h('details', {}, h('summary', {}, `${done.length} done`), h('ul.tasks', {}, done.slice(0, 50).map(taskRow))) : null,
          doc.goals.length ? title('Goals') : null, doc.goals.map(g => { const l = [...g.milestones].sort(by(m => m.position)), n = l.filter(m => m.completedAt != null).length; return h('details.goal', {}, h('summary', {}, h('b', {}, g.title), bar(g.completedAt != null ? 1 : l.length ? n / l.length : 0), h('small', {}, [g.completedAt != null ? 'Reached' : l.length ? `${n} of ${l.length}` : 'Open', g.targetDate != null && `until ${shortDay(toDate(g.targetDate))}`].filter(Boolean).join(', '))), g.notes ? h('p', {}, g.notes) : null, h('ul.tasks', {}, l.map(m => h('li', {}, h('span.tick' + (m.completedAt != null ? '.done' : ''), {}, m.completedAt != null ? icon('check', 13) : null), m.title)))); })))];
  },
  funds({ doc, now }) {
    const codes = currencies(doc), code = codes.includes(state.currency) ? state.currency : codes[0], month = state.month || now, r = moneyReport(doc, code, now, month), today = moneyReport(doc, code, now), top = Math.max(...r.months.flatMap(m => [m.income, m.spent]), 1), m = r.months.at(-1), biggest = r.categories[0]?.[1] || 1;
    const move = n => set({ month: new Date(month.getFullYear(), month.getMonth() + n, 1) }), inMonth = r.transactions.filter(t => { const d = toDate(t.date); return d.getFullYear() === month.getFullYear() && d.getMonth() === month.getMonth(); }), list = state.allMoney ? r.transactions : inMonth;
    return [hero('funds', 330, h('div.balance', {}, h('div', {}, h('p', {}, 'You have'), h('h1', { class: figure(today.balance).length > 10 ? 'long' : null }, signed(today.balance)), h('b', {}, code), today.setAside ? h('p', {}, `${figure(today.setAside)} of it saved for goals`) : null),
          h('figure.chart', { role: 'img', 'aria-label': r.months.map(x => `${fmt(x.month, { month: 'long' })}: ${figure(x.income)} came in, ${figure(x.spent)} went out`).join('. ') }, r.months.map(x => h('div', {}, h('span', {}, h('i', { title: figure(x.income), style: { height: `${x.income / top * 100}%` } }), h('i.out', { title: figure(x.spent), style: { height: `${x.spent / top * 100}%` } })), h('small', {}, fmt(x.month, { month: 'short' })))), h('figcaption', {}, h('span', {}, h('i'), 'came in'), h('span', {}, h('i.out'), 'went out'))))),
      h('div.funds', {}, h('section', {}, h('div.toolbar', {}, stepper(fmt(month, { month: 'long', year: 'numeric' }), () => move(-1), () => move(1)), codes.length > 1 ? chips('Currency', codes.map(c => [c, c]), code, c => set({ currency: c })) : null),
          title('Where it went', h('small', {}, money(m.spent, code))), r.categories.length ? null : quiet('No expenses this month.'),
          r.categories.map(([name, amount]) => { const b = doc.money.budgets.find(x => x.category === name && x.currency === code), limit = b && units(b.amount); return h('div.spend', {}, h('div', {}, h('b', {}, name || 'Without a category'), h('span', {}, figure(amount), limit ? h('small', {}, ` of ${figure(limit)}`) : null)), bar(limit ? amount / limit : amount / biggest, limit && amount > limit)); }),
          r.savings.map(s => { const has = sum(s.contributions, c => units(c.amount)), share = has / units(s.target); return h('div.saving', {}, h('div', {}, h('small', {}, 'Saving for'), h('b', {}, s.title)), h('strong', {}, `${Math.floor(share * 100)}%`), bar(share), h('small', {}, `${figure(has)} of ${figure(units(s.target))}`)); }),
          r.loans.filter(l => l.settledAt == null).map(l => h('div.loan', {}, h('div', {}, h('b', {}, l.direction === 'lent' ? `${l.person} owes you` : `You owe ${l.person}`), h('small', { class: l.dueAt != null && toDate(l.dueAt) < startOfDay(now) ? 'late' : null }, l.dueAt != null ? `Until ${shortDay(toDate(l.dueAt))}` : 'No date')), h('strong', {}, figure(l.left)))),
          r.repeating.length ? [title('Repeating'), r.repeating.map(x => h('div.loan', {}, h('div', {}, h('b', {}, x.notes || x.category), h('small', {}, `${repeats(x.rule)}, next ${shortDay(toDate(x.nextDate))}`)), h('strong', {}, `${x.kind === 'expense' ? '−' : '+'}${figure(units(x.amount))}`)))] : null,
          r.holdings.length ? [title('Investments'), r.holdings.map(x => { const gain = units(x.value) + units(x.returns) - units(x.cost); return h('div.loan', {}, h('div', {}, h('b', {}, x.name), h('small', {}, `${gain < 0 ? 'Down' : 'Up'} ${figure(gain)}`)), h('strong', {}, figure(units(x.value)))); })] : null,
          h('div.loan.worth', {}, h('div', {}, h('b', {}, 'Net worth'), h('small', {}, 'An estimate, from what you recorded')), h('strong', {}, signed(today.netWorth)))),
        h('section', {}, h('div.toolbar', {}, title('Transactions'), chips('Show', [[false, 'This month'], [true, 'All']], !!state.allMoney, v => set({ allMoney: v, limit: 60 }))), list.length ? h('table', {}, h('tbody', {}, list.slice(0, state.limit).map(t => h('tr', {}, h('td', {}, shortDay(toDate(t.date))), h('td', {}, h('b', {}, t.notes || t.category || { opening: 'Starting balance', income: 'Income', expense: 'Expense' }[t.kind], t.waiting ? cloud() : null), t.notes ? h('small', {}, t.category) : null), h('td.' + (t.kind === 'expense' ? 'out' : 'in'), {}, `${t.kind === 'expense' ? '−' : '+'}${figure(units(t.amount))}`))))) : quiet('Nothing recorded this month.'), more(list, state.limit)))];
  },
  mind({ doc, now }) {
    const due = dueCards(doc, now), m = doc.mind, days = streak(doc, now), subject = id => m.subjects.find(s => s.id === id)?.title, tabs = { notes, books, cards, subjects, quizzes };
    function notes() {
      const list = [...m.notes].sort(by(n => n.updatedAt || 0, true)), chosen = list.find(n => n.id === state.note) || list[0]; if (!chosen) return quiet('No notes yet. Write the first one on your iPhone.');
      return h('div.notes', {}, h('nav', { 'aria-label': 'Notes' }, list.map(n => h('button', { 'aria-current': n === chosen ? 'true' : null, on: { click: () => set({ note: n.id }) } }, h('b', {}, n.title || 'Without a title'), h('small', {}, [n.isFavourite && '★', n.category, n.updatedAt != null && shortDay(toDate(n.updatedAt))].filter(Boolean).join('  '))))),
        h('article', {}, h('div.write-top', {}, h('h2', {}, chosen.title || 'Without a title', chosen.waiting ? cloud() : null), button('Change this note', 'pen', () => writeDialog('note', chosen))), h('small', {}, [chosen.updatedAt != null && `Changed ${longDay(toDate(chosen.updatedAt))}`, chosen.category, subject(chosen.subject), chosen.tags].filter(Boolean).join(', ')), paragraphs(chosen.body),
          chosen.attachments.map(a => h('button.file', { on: { click: () => { const u = URL.createObjectURL(new Blob([bytesOf(a.data)])), l = h('a', { href: u, download: a.name }); l.click(); setTimeout(() => URL.revokeObjectURL(u), 9999); } } }, icon('clip', 16), a.name)),
          chosen.related.length ? h('div.related', {}, h('small', {}, 'Belongs together with'), chosen.related.map(id => list.find(n => n.id === id)).filter(Boolean).map(n => h('button.more', { on: { click: () => set({ note: n.id }) } }, n.title))) : null));
    }
    function books() {
      const list = [...(doc.library?.books || [])].sort(by(b => b.openedAt || b.addedAt || 0, true)); if (!list.length) return quiet('No books yet. Add your own PDFs on your iPhone: AnoMind, Books.');
      return h('div.deck', {}, list.map(b => { const marks = b.marks.filter(x => x.text || x.note).sort((x, y) => x.page - y.page || (y.shape[1] || 0) - (x.shape[1] || 0)); return h('section.subject', {}, h('b', {}, b.title), bar(b.pageCount > 1 ? b.page / (b.pageCount - 1) : 0), h('small', {}, `Page ${b.page + 1} of ${b.pageCount}`),
        marks.length ? h('details', {}, h('summary', {}, plural(marks.length, 'mark')), marks.map(x => h('div.mark', { style: { borderColor: ['#ffd84d', '#8fdcb4', '#f7a8c0', '#9cc4ff'][x.color] || '#ffd84d' } }, x.text ? h('p', {}, x.text) : null, x.note ? h('b', {}, x.note) : null, h('small', {}, `Page ${x.page + 1}`)))) : null); }));
    }
    function cards() { return m.cards.length ? h('div.deck', {}, [...due, ...m.cards.filter(c => !due.includes(c))].slice(0, state.limit).map(c => h('details.card' + (due.includes(c) ? '.due' : ''), {}, h('summary', {}, c.front), h('p', {}, c.back), h('small', {}, [subject(c.subject), due.includes(c) ? 'today' : c.dueAt != null ? `again ${shortDay(toDate(c.dueAt))}` : 'new'].filter(Boolean).join(', ')))), more(m.cards, state.limit)) : quiet('No flashcards yet.'); }
    function subjects() { return m.subjects.length ? h('div.deck', {}, m.subjects.map(s => { const o = [...s.objectives].sort(by(x => x.position)), n = o.filter(x => x.completedAt != null).length, hours = sum(s.sessions, x => x.minutes) / 60; return h('section.subject', {}, h('b', {}, s.title), paragraphs(s.notes || ''), o.length ? [bar(n / o.length), h('ul.tasks', {}, o.map(x => h('li', {}, h('span.tick' + (x.completedAt != null ? '.done' : ''), {}, x.completedAt != null ? icon('check', 13) : null), x.title)))] : null, h('small', {}, [`${hours.toFixed(1)} hours learned`, plural(m.notes.filter(x => x.subject === s.id).length, 'note'), plural(m.cards.filter(x => x.subject === s.id).length, 'card')].join(', '))); })) : quiet('No subjects yet.'); }
    function quizzes() { return m.quizzes.length ? h('div.deck', {}, m.quizzes.map(q => { const a = [...q.attempts].sort(by(x => x.date, true)), best = a.length ? Math.max(...a.map(x => x.correct / x.total)) : null; return h('section.subject', {}, h('b', {}, q.title), h('small', {}, [plural(q.questions.length, 'question'), best != null ? `best ${Math.round(best * 100)}%` : 'not played yet'].join(', ')), h('details', {}, h('summary', {}, 'Questions and answers'), q.questions.map(x => h('p', {}, h('b', {}, x.prompt), ' ', x.answer)))); })) : quiet('No quizzes yet.'); }
    const card = due[0];
    return [hero('mind', 290, h('div.cards', {}, h('div', {}, h('h1', {}, 'AnoMind'), h('p', {}, [due.length === 1 ? '1 card is waiting' : `${due.length} cards are waiting`, days ? `${plural(days, 'day')} in a row` : ''].filter(Boolean).join(', '))), h('button.stack.big', { 'aria-label': card ? 'Turn the card over' : null, on: { click: () => card && set({ turned: !state.turned }) } }, h('i'), h('i'), h('b', {}, card ? state.turned ? card.back : card.front : 'All cards known')))),
      h('div.mind', {}, chips('Show', [['notes', 'Notes'], ['books', 'Books'], ['cards', 'Flashcards'], ['subjects', 'Subjects'], ['quizzes', 'Quizzes']], state.tab, t => set({ tab: t, limit: 60 })), tabs[state.tab]())];
  },
  cinema({ doc, now }) {
    const all = doc.cinema.movies, going = all.filter(isGoingOn).sort(by(lastSeen, true)), waiting = all.filter(m => m.isWatchlisted).sort(by(m => m.addedAt || 0, true)), seen = all.filter(isWatched).sort(by(lastSeen, true)), loved = all.filter(m => m.isFavourite), top = going[0] || waiting[0], nights = doc.cinema.nights.filter(n => toDate(n.date) > now).sort(by(n => n.date)), night = nights[0];
    const open = m => () => { set({ movie: m.id }); }, shelf = (name, list, note) => list.length ? [title(name, h('small', {}, list.length)), h('div.shelf', {}, list.map(m => h('button', { on: { click: open(m) } }, poster(m), h('b', {}, m.title), h('small', {}, note(m)))))] : null, kind = m => [isSeries(m) && 'Series', m.year].filter(Boolean).join(', ');
    return [hero('cinema', 430, h('div.feature', {}, h('p', {}, top ? going[0] ? 'Where you stopped' : 'Waiting on your watchlist' : ''), h('h1', { class: (top?.title || '').length > 26 ? 'long' : null }, top?.title || 'What shall we watch?'), h('p', {}, top ? going[0] ? nextEpisode(top) : top.year || '' : 'Your watchlist is empty.'), night && h('div.ticket', {}, h('div', {}, h('b', {}, night.title), h('small', {}, `${longDay(toDate(night.date))}, ${time(toDate(night.date))}`)), icon('cinema', 24)))),
      h('div.cinema', {}, going.length ? [title('Continue watching'), h('div.wide', {}, going.map(m => h('button.go', { on: { click: open(m) } }, poster(m), h('span', {}, h('b', {}, m.title), h('span', {}, nextEpisode(m)), h('small', {}, `${plural(m.episodes.length, 'episode')} seen`)))))] : null,
        shelf('Your watchlist', waiting, kind), shelf('Favourites', loved, kind), shelf('Watched', seen, m => m.stars ? stars(m.stars) : kind(m)), doc.cinema.collections.map(c => shelf(c.title, c.movies.map(id => all.find(m => m.id === id)).filter(Boolean), kind)), all.length ? null : quiet('No movies yet. Find some in AnoCinema on your iPhone.')),
      all.some(m => m.id === state.movie) && movieDialog(all.find(m => m.id === state.movie))];
  },
  diary({ doc, now }) {
    const month = state.diaryMonth || now, inMonth = d => d.getFullYear() === month.getFullYear() && d.getMonth() === month.getMonth(), all = [...doc.diary.entries].sort(by(e => e.date, true)), entries = state.diaryAll ? all : all.filter(e => inMonth(toDate(e.date))), first = new Date(month.getFullYear(), month.getMonth(), 1), count = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate(), move = n => set({ diaryMonth: new Date(month.getFullYear(), month.getMonth() + n, 1), diaryAll: false });
    const memories = all.filter(e => { const d = toDate(e.date); return d.getDate() === now.getDate() && d.getMonth() === now.getMonth() && d.getFullYear() < now.getFullYear(); }), last = all.find(e => e.text);
    return [hero('diary', 280, h('blockquote', { class: (last?.text || '').length > 130 ? 'long' : null }, memories[0]?.text || last?.text || 'One line is enough.'), h('p', {}, memories[0] ? `On this day in ${toDate(memories[0].date).getFullYear()}` : last ? longDay(toDate(last.date)) : 'Write the first one on your iPhone')),
      h('div.diary', {}, h('section', {}, entries.length ? null : quiet('Nothing was written this month.'), entries.slice(0, state.limit).map(e => { const d = toDate(e.date); return h('article' + (e.isFavourite ? '.fav' : ''), { 'data-day': dayKey(d) }, h('div.when', {}, h('b', {}, d.getDate()), h('small', {}, fmt(d, state.diaryAll ? { month: 'short', year: 'numeric' } : { weekday: 'long' }))),
            h('div', {}, e.prompt && h('q', {}, e.prompt), paragraphs(e.text), e.media.length ? h('div.media', { 'data-media': e.id }, [...e.media].sort(by(x => x.position)).map(x => h('div', { 'data-kind': x.kind, 'data-id': x.id }))) : null, h('small', {}, [['', '😞', '😕', '😐', '🙂', '😄'][e.mood || 0], time(d)].filter(Boolean).join('  '), e.isFavourite && icon('heart', 14), e.place && [icon('pin', 13), e.place.name], e.waiting && cloud()))); }), more(entries, state.limit)),
        h('aside', {}, h('div.toolbar', {}, stepper(fmt(month, { month: 'long', year: 'numeric' }), () => move(-1), () => move(1))), h('div.month', {}, ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map(x => h('small', {}, x)), [...Array((first.getDay() + 6) % 7)].map(() => h('i')), [...Array(count)].map((_, i) => { const d = new Date(month.getFullYear(), month.getMonth(), i + 1), has = all.some(x => sameDay(toDate(x.date), d)); return h(has ? 'button' : 'span', { class: [has && 'has', sameDay(d, now) && 'now'].filter(Boolean).join(' ') || null, 'aria-label': has ? `Entry of ${longDay(d)}` : null, on: has ? { click: () => document.querySelector(`[data-day="${dayKey(d)}"]`)?.scrollIntoView({ behavior: 'smooth', block: 'center' }) } : null }, i + 1); })),
          h('p.quiet', {}, `${plural(all.length, 'moment')} kept`), h('button.more', { on: { click: () => set({ diaryAll: !state.diaryAll, limit: 60 }) } }, state.diaryAll ? 'Show one month' : 'Show all of them')))];
  },
  faith({ doc, now }) {
    const verse = quoteOfTheDay(now, SCRIPTURE, doc.settings.hiddenQuotes), p = state.palette, names = { intention: 'Intentions', journal: 'Journal', reflection: 'Reflections', reading: 'Reading' };
    return [hero('faith', 430, h('blockquote', { class: verse[0].length > 150 ? 'long' : null }, verse[0]), h('cite', {}, verse[1])), h('div.faith', {}, h('section', {}, title('My practices'), doc.faith.practices.length ? null : quiet('No practices yet.'), doc.faith.practices.map(x => h('div.practice', {}, h('b', {}, x.title), h('small', {}, [x.weekdays === 127 ? 'Every day' : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].filter((_, i) => x.weekdays >> i & 1).join(', '), x.reminderMinute != null && `${String(Math.floor(x.reminderMinute / 60)).padStart(2, '0')}:${String(x.reminderMinute % 60).padStart(2, '0')}`].filter(Boolean).join(', ')),
          h('div.windows', { role: 'img', 'aria-label': `Done on ${[-6, -5, -4, -3, -2, -1, 0].filter(n => x.doneDays.some(v => sameDay(toDate(v), addDays(now, n)))).length} of the last 7 days` }, [-6, -5, -4, -3, -2, -1, 0].map((n, i) => { const d = addDays(now, n), done = x.doneDays.some(v => sameDay(toDate(v), d)); return h('span', {}, h('i', { style: { background: done ? hex(p.glass[[1, 4, 5, 8, 2, 6, 10][i]]) : null } }), h('small', {}, fmt(d, { weekday: 'narrow' }))); })))),
        quiet('Douay-Rheims Bible. It does not replace the Church’s own prayer books and calendar.')),
      h('section', {}, Object.entries(names).map(([kind, name]) => { const l = doc.faith.entries.filter(e => e.kind === kind).sort(by(e => (e.completedAt != null ? 0 : 1e12) + e.date, true)); return l.length ? [title(name), l.map(e => h('details.intention' + (e.completedAt != null ? '.done' : ''), {}, h('summary', {}, h('b', {}, e.title || e.text.slice(0, 60)), h('small', {}, [e.source, e.completedAt != null ? kind === 'intention' ? 'answered' : 'finished' : '', shortDay(toDate(e.date))].filter(Boolean).join(', '))), paragraphs(e.text)))] : null; })))];
  },
};
function movieDialog(m) {
  const seasons = {}; for (const e of m.episodes || []) (seasons[e.season] ||= []).push(e.number);
  return h('dialog', { 'aria-label': m.title, on: { close: () => set({ movie: null }), click: e => e.target.tagName === 'DIALOG' && e.target.close() } }, h('div.sheet', {}, poster(m), h('div', {}, h('h2', {}, m.title), h('small', {}, [isSeries(m) ? 'Series' : 'Movie', m.year].filter(Boolean).join(', ')), m.stars ? stars(m.stars) : null, paragraphs(m.review || ''),
    Object.entries(seasons).sort((a, b) => a[0] - b[0]).map(([s, l]) => h('p', {}, h('b', {}, s === '0' ? 'Specials' : `Season ${s}`), ' ', l.sort((a, b) => a - b).join(', '))), (m.episodes || []).filter(e => e.stars || e.note).sort((a, b) => a.season - b.season || a.number - b.number).map(e => h('p.rated', {}, h('b', {}, e.season ? `Season ${e.season}, episode ${e.number}` : `Special ${e.number}`), e.stars ? stars(e.stars) : null, e.note ? h('span', {}, e.note) : null)), m.viewings.length ? h('p', {}, h('b', {}, 'Watched '), [...m.viewings].sort(by(v => v.date, true)).map(v => shortDay(toDate(v.date))).join(', ')) : null, h('small', {}, [m.isWatchlisted && 'On your watchlist', m.isFavourite && 'Favourite', m.isPaused && 'Paused'].filter(Boolean).join(', '))), button('Close', 'close', e => e.target.closest('dialog').close())));
}
function searchView() {
  const found = searchAll(state.doc, state.query);
  return h('div.results', {}, h('h1', {}, found.length ? plural(found.length, 'result') : `Nothing with “${state.query}”`), found.slice(0, state.limit).map(f => h('button', { on: { click: () => go(f.section, { ...f.goTo, query: '' }) } }, h('i', { style: { background: `var(--fill-${f.section})` } }, icon(f.section, 17)), h('span', {}, h('b', {}, f.title.length > 160 ? f.title.slice(0, 160) + '…' : f.title), f.more ? h('small', {}, f.more.slice(0, 140)) : null), h('small', {}, [f.kind, f.date && shortDay(f.date)].filter(Boolean).join(', ')))), more(found, state.limit));
}

function go(section, change = {}) { state.limit = 60; Object.assign(state, { section, query: '' }, change); render(); document.querySelector('main').scrollTop = 0; }
function colours() {
  const look = state.doc?.settings.appearance, dark = look === 'dark' || look !== 'light' && matchMedia('(prefers-color-scheme: dark)').matches;
  const p = state.palette = adapted(state.doc?.settings.palette, dark), root = document.documentElement, s = state.query ? 'home' : state.section, put = (k, v) => root.style.setProperty(k, v);
  root.dataset.dark = p.dark || s === 'cinema';
  for (const n of Object.keys(p.accent)) { put(`--${n}`, hex(p.accent[n])); put(`--fill-${n}`, hex(n === 'funds' ? 0xB8720F : mix(p.fill[n], 0x000000, .05))); }
  put('--accent', hex(s === 'cinema' ? mix(p.fill.cinema, 0xFFFFFF, .5) : p.accent[s])); put('--pill', hex(s === 'funds' ? p.gold : mix(p.fill[s], 0xFFFFFF, .12))); put('--pilltext', s === 'funds' ? hex(NAVY) : '#fff');
  for (const [k, v] of Object.entries({ gold: p.gold, ink: p.ink, fundsbg: p.funds[0], fundsband: p.funds[1], mindbg: p.mind[0], diary0: p.diary[0], diary1: p.diary[1], diary2: p.diary[2], cinema1: p.cinema[1], cinema2: p.cinema[2], day0: p.day[0] })) put(`--${k}`, hex(v));
  for (let i = 0; i < 6; i++) put(`--glass${i}`, hex(p.glass[i]));
  put('--page', s === 'cinema' ? hex(p.cinema[2]) : p.dark ? hex(NIGHT) : s === 'mind' ? hex(mix(p.mind[1], 0xFFFFFF, .91)) : s === 'diary' ? hex(mix(p.diary[1], 0xFFFFFF, .94)) : '#f6f5fc');
}
function render() {
  if (!state.doc) return;
  colours();
  const s = state.section, main = h('main', { class: state.query ? 's-search' : `s-${s}`, tabindex: '-1' }, state.query ? searchView() : VIEWS[s](state)), old = document.querySelector('main'), top = old?.scrollTop || 0;
  if (!document.querySelector('.sidebar')) document.body.replaceChildren(sidebar(), main); else old.replaceWith(main);
  for (const b of document.querySelectorAll('.sidebar button[data-to]')) { const on = !state.query && b.dataset.to === s; b.classList.toggle('on', on); if (on) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current'); }
  const field = document.querySelector('.find input'); if (field.value !== state.query) field.value = state.query;
  document.querySelector('.fresh').replaceChildren(...[state.waiting.length ? h('button.waits', { on: { click: waitingDialog } }, icon('cloud', 17), `${state.waiting.length} waiting for your iPhone`) : null, h('b', {}, 'From your iPhone'), h('span', {}, `${state.linked ? 'As of' : 'Backup of'} ${longDay(toDate(state.doc.createdAt))}, ${time(toDate(state.doc.createdAt))}`), h('button', { on: { click: start } }, icon('folder', 15), 'Open another')].filter(Boolean));
  main.scrollTop = top; main.querySelector('dialog')?.showModal(); paint(); showMedia();
}
function sidebar() {
  return h('nav.sidebar', { 'aria-label': 'Sections' }, h('img', { src: BRAND, alt: 'AnoDomino, beyond the limits' }), h('label.find', {}, icon('search', 17), h('input', { type: 'search', placeholder: 'Search everything', 'aria-label': 'Search everything', on: { input: e => { state.limit = 60; set({ query: e.target.value.trim() ? e.target.value : '' }); } } })),
    h('button.new', { on: { click: () => writeDialog() } }, icon('plus'), 'New'),
    SECTIONS.map(([id, name]) => h('button', { 'data-to': id, on: { click: () => go(id) } }, icon(id), name)), h('div.fresh'));
}
function paint() { document.querySelectorAll('canvas[data-art]').forEach(c => paintHero(c, c.dataset.art, state.palette, { now: state.now, name: state.doc?.settings.displayName || '' })); }

// Photos, videos and voice notes are opened one by one, when their entry comes into view.
const shown = new Map(), watcher = new IntersectionObserver(l => l.forEach(x => { if (x.isIntersecting) { watcher.unobserve(x.target); fillMedia(x.target); } }), { rootMargin: '400px' });
function showMedia() { document.querySelectorAll('[data-media]').forEach(x => watcher.observe(x)); }
async function fillMedia(box) {
  const entry = state.doc.diary.entries.find(e => e.id === box.dataset.media);
  for (const place of box.children) {
    const item = entry.media.find(x => x.id === place.dataset.id); if (!shown.has(item.id)) shown.set(item.id, folder.mediaURL(item, state.password).catch(() => null));
    const url = await shown.get(item.id), name = { photo: 'Photo', video: 'Video', audio: 'Voice note' }[item.kind];
    if (!url) { shown.delete(item.id); place.replaceChildren(h('small.absent', {}, `${name}: not in this folder. Make a media backup on your iPhone.`)); continue; }
    place.replaceChildren(item.kind === 'photo' ? h('img', { src: url, alt: `Photo of ${longDay(toDate(entry.date))}`, on: { click: e => e.target.classList.toggle('full') } }) : h(item.kind, { src: url, controls: true, preload: 'metadata', 'aria-label': name }));
  }
}
matchMedia('(prefers-color-scheme: dark)').addEventListener('change', render);
window.addEventListener('resize', paint);
document.addEventListener('keydown', e => { if (e.key === 'f' && (e.metaKey || e.ctrlKey) && state.doc) { e.preventDefault(); document.querySelector('.find input').focus(); } if (e.key === 'Escape' && state.query) set({ query: '' }); });
