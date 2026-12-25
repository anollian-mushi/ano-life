// Reading a backup. Dates in it are seconds since 1 January 2001. The rules are those of AnoCore; tests compare both.
const toDate = s => s == null ? null : new Date((s + 978307200) * 1000);
const dayKey = d => `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
const sameDay = (a, b) => !!a && !!b && dayKey(a) === dayKey(b);
const startOfDay = d => { const x = new Date(d); x.setHours(0, 0, 0, 0); return x; };
const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
const daysBetween = (a, b) => Math.round((startOfDay(b) - startOfDay(a)) / 86400000);
const minutesOf = d => d.getHours() * 60 + d.getMinutes();
const fmt = (d, o) => new Intl.DateTimeFormat('en-GB', o).format(d);
const time = d => fmt(d, { hour: '2-digit', minute: '2-digit' });
const shortDay = d => fmt(d, { day: 'numeric', month: 'short', ...(d.getFullYear() !== state.now.getFullYear() ? { year: 'numeric' } : {}) });
const longDay = d => fmt(d, { weekday: 'long', day: 'numeric', month: 'long' });
const plural = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;
const by = (f, down) => (a, b) => (f(a) < f(b) ? -1 : f(a) > f(b) ? 1 : 0) * (down ? -1 : 1);

// Amounts are exact text. They are counted in ten-thousandths, as whole numbers.
const units = text => Math.round(Number(text) * 10000);
const figure = u => new Intl.NumberFormat('en-GB', { maximumFractionDigits: 2 }).format(Math.abs(u) / 10000);
const signed = u => (u < 0 ? '−' : '') + figure(u);
const money = (u, code) => `${u < 0 ? '−' : ''}${code} ${figure(u)}`;
const sum = (list, f) => list.reduce((t, x) => t + f(x), 0);
const decimals = code => ['JPY', 'UGX'].includes(code) ? 0 : 2;
// Halves go to the even neighbour, as in the app. The tiny margin forgives what binary numbers lose.
const halfEven = x => { const low = Math.floor(x), rest = x - low; return Math.abs(rest - .5) < 1e-7 ? low + (low % 2) : Math.round(x); };

function loanStatus(l, now) {
  const principal = units(l.amount), repaid = sum(l.repayments, r => units(r.amount)), percent = Number(l.interestPercent), step = 10 ** (4 - decimals(l.currency));
  const end = l.settledAt != null && toDate(l.settledAt) < now ? toDate(l.settledAt) : now, days = Math.max(0, daysBetween(toDate(l.startedAt), end));
  const raw = l.interestKind === 'flat' ? principal * percent / 100 : l.interestKind === 'yearly' ? principal * percent / 100 * days / 365 : 0, interest = halfEven(raw / step) * step;
  return { principal, repaid, interest, left: l.settledAt != null ? 0 : Math.max(0, principal + interest - repaid), effect: !l.affectsBalance ? 0 : l.direction === 'lent' ? repaid - principal : principal - repaid };
}
function moneyReport(doc, currency, now, month = now) {
  const m = doc.money, own = l => l.filter(x => x.currency === currency), all = own(m.transactions), loans = own(m.loans).map(l => ({ ...l, ...loanStatus(l, now) }));
  const of = (kind, d) => all.filter(t => t.kind === kind && toDate(t.date).getFullYear() === d.getFullYear() && toDate(t.date).getMonth() === d.getMonth()), total = l => sum(l, t => units(t.amount));
  const months = [5, 4, 3, 2, 1, 0].map(n => { const d = new Date(month.getFullYear(), month.getMonth() - n, 1); return { month: d, income: total(of('income', d)), spent: total(of('expense', d)) }; });
  const groups = {}; for (const t of of('expense', month)) groups[t.category] = (groups[t.category] || 0) + units(t.amount);
  const recorded = sum(all, t => (t.kind === 'expense' ? -1 : 1) * units(t.amount)), holdings = own(m.investments);
  const balance = recorded + sum(holdings, h => units(h.returns) - (h.paidFromBalance ? units(h.cost) : 0)) + sum(loans, l => l.effect);
  const setAside = sum(own(m.savings), s => sum(s.contributions, c => units(c.amount))), invested = sum(holdings, h => units(h.value));
  return { balance, setAside, invested, netWorth: balance + invested + sum(loans, l => l.direction === 'lent' ? l.left : -l.left), months, loans, holdings, savings: own(m.savings), repeating: own(m.repeating).sort(by(r => r.nextDate)),
    categories: Object.entries(groups).sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1)), transactions: all.sort(by(t => t.date, true)) };
}
function currencies(doc) {
  const used = new Set([doc.settings.currency || 'TZS']); for (const l of Object.values(doc.money)) for (const x of l) if (x.currency) used.add(x.currency); return [...used];
}
function streak(doc, now) {
  const m = doc.mind, days = new Set([...m.subjects.flatMap(s => s.sessions).map(s => s.startedAt), ...m.cards.flatMap(c => c.reviews).map(r => r.date), ...m.quizzes.flatMap(q => q.attempts).map(a => a.date), ...m.triviaAttempts.map(a => a.date)].map(s => dayKey(toDate(s))));
  let d = startOfDay(now), n = 0; if (!days.has(dayKey(d))) d = addDays(d, -1); while (days.has(dayKey(d))) { n++; d = addDays(d, -1); } return n;
}
const dueCards = (doc, now) => doc.mind.cards.filter(c => c.dueAt == null || toDate(c.dueAt) <= now).sort(by(c => c.dueAt ?? -1e12));
function repeats(rule) {
  if (!rule) return ''; const [kind, n = '1'] = rule.split('/'), word = { daily: 'day', weekly: 'week', monthly: 'month', yearly: 'year' }[kind]; return !word ? '' : n === '1' ? `Every ${word}` : `Every ${n} ${word}s`;
}
function dayItems(doc, day) {
  const from = startOfDay(day), to = addDays(from, 1);
  const acts = doc.activities.filter(a => toDate(a.start) < to && (toDate(a.end) > from || a.start === a.end && toDate(a.start) >= from)).map(a => ({ title: a.title, at: toDate(a.start), end: toDate(a.end), done: a.isCompleted, important: a.priority === 2, note: a.category }));
  const tasks = doc.tasks.filter(t => sameDay(toDate(t.dueDate), day)).map(t => { const r = toDate(t.reminderAt); return { title: t.title, at: sameDay(r, day) ? r : null, done: t.isCompleted, important: t.priority === 2, note: 'Task' }; });
  return [...acts, ...tasks].sort(by(i => i.at ? +i.at : Infinity));
}
const isSeries = m => m.tmdbID < 0;
const isWatched = m => isSeries(m) ? !!m.isFinished : m.viewings.length > 0;
const isGoingOn = m => isSeries(m) && (m.episodes || []).length > 0 && !m.isFinished && !m.isPaused;
const lastSeen = m => Math.max(0, ...(m.episodes || []).map(e => e.date || 0), ...m.viewings.map(v => v.date));
const furthest = m => [...(m.episodes || [])].filter(e => e.season > 0).sort((a, b) => a.season - b.season || a.number - b.number).at(-1);
const nextEpisode = m => { const last = furthest(m); return last ? `After season ${last.season}, episode ${last.number}` : ''; };
/** Only the days of hidden quotations get another one, from half the list further on, as in Quotes.swift. */
function quoteOfTheDay(now, list = QUOTES, hidden = []) {
  const n = list.length, day = daysBetween(new Date(2026, 0, 1), now), i = ((day % n) + n) % n, gone = new Set(hidden); if (!gone.has(list[i][0])) return list[i];
  for (let k = 0; k < n; k++) { const other = list[(i + Math.floor(n / 2) + k) % n]; if (!gone.has(other[0])) return other; } return list[i];
}

/** Everything that contains all the words. */
function searchAll(doc, text) {
  const words = text.toLocaleLowerCase().split(/\s+/).filter(Boolean), found = []; if (!words.length) return found;
  const add = (section, kind, title, more, date, goTo = {}) => { const all = `${title} ${more || ''}`.toLocaleLowerCase(); if (words.every(w => all.includes(w))) found.push({ section, kind, title: title || more, more: title ? more : '', date: toDate(date), goTo }); };
  for (const t of doc.tasks) add('day', 'Task', t.title, [t.notes, t.category].filter(Boolean).join(', '), t.dueDate, t.dueDate != null ? { week: toDate(t.dueDate) } : {});
  for (const a of doc.activities) add('day', 'Plan', a.title, [a.notes, a.category].filter(Boolean).join(', '), a.start, { week: toDate(a.start) });
  for (const g of doc.goals) add('day', 'Goal', g.title, [g.notes, ...g.milestones.map(m => m.title)].filter(Boolean).join(', '), g.targetDate);
  for (const t of doc.money.transactions) add('funds', 'Money', t.notes || t.category, [t.category, figure(units(t.amount)), t.currency].join(' '), t.date, { currency: t.currency, month: toDate(t.date) });
  for (const l of doc.money.loans) add('funds', 'Loan', l.person, l.notes, l.startedAt, { currency: l.currency });
  for (const b of doc.library?.books || []) { add('mind', 'Book', b.title, '', b.openedAt || b.addedAt, { tab: 'books' }); for (const x of b.marks) if (x.text || x.note) add('mind', 'Mark', x.text || x.note, [x.text && x.note, b.title].filter(Boolean).join(', '), x.createdAt, { tab: 'books' }); }
  for (const n of doc.mind.notes) add('mind', 'Note', n.title, [n.body, n.tags, n.category].filter(Boolean).join(' '), n.updatedAt, { tab: 'notes', note: n.id });
  for (const c of doc.mind.cards) add('mind', 'Flashcard', c.front, c.back, null, { tab: 'cards' });
  for (const s of doc.mind.subjects) add('mind', 'Subject', s.title, s.notes, null, { tab: 'subjects' });
  for (const m of doc.cinema.movies) add('cinema', isSeries(m) ? 'Series' : 'Movie', m.title, [m.year, m.review].filter(Boolean).join(' '), null, { movie: m.id });
  for (const e of doc.diary.entries) add('diary', 'Diary', '', [e.text, e.prompt, e.place?.name].filter(Boolean).join(' '), e.date, { diaryMonth: toDate(e.date) });
  for (const e of doc.faith.entries) add('faith', { intention: 'Intention', journal: 'Journal', reflection: 'Reflection', reading: 'Reading' }[e.kind], e.title, [e.text, e.source].filter(Boolean).join(' '), e.date);
  return found.sort(by(f => f.date ? +f.date : 0, true));
}
