// Reading a backup. Dates in it are seconds since 1 January 2001.
const toDate = s => s == null ? null : new Date((s + 978307200) * 1000);
const dayKey = d => `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
const sameDay = (a, b) => !!a && !!b && dayKey(a) === dayKey(b);
const startOfDay = d => { const x = new Date(d); x.setHours(0, 0, 0, 0); return x; };
const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
const minutesOf = d => d.getHours() * 60 + d.getMinutes();
const fmt = (d, o) => new Intl.DateTimeFormat('en-GB', o).format(d);
const time = d => fmt(d, { hour: '2-digit', minute: '2-digit' });
// Amounts are exact text. Ten thousandths are enough for every currency and stay exact as whole numbers.
const units = text => Math.round(Number(text) * 10000);
const figure = u => new Intl.NumberFormat('en-GB', { maximumFractionDigits: 2 }).format(Math.abs(u) / 10000);
const money = (u, code) => `${u < 0 ? '−' : ''}${code} ${figure(u)}`;
const sum = (list, f) => list.reduce((t, x) => t + f(x), 0);

function moneyReport(doc, currency, now) {
  const all = doc.money.transactions.filter(t => t.currency === currency), sign = t => t.kind === 'expense' ? -1 : 1;
  const inMonth = (t, m) => { const d = toDate(t.date); return d.getFullYear() === m.getFullYear() && d.getMonth() === m.getMonth(); };
  const months = [5, 4, 3, 2, 1, 0].map(n => { const m = new Date(now.getFullYear(), now.getMonth() - n, 1), l = all.filter(t => inMonth(t, m)); return { month: m, income: sum(l.filter(t => t.kind === 'income'), t => units(t.amount)), spent: sum(l.filter(t => t.kind === 'expense'), t => units(t.amount)) }; });
  const spent = {}; for (const t of all) if (t.kind === 'expense' && inMonth(t, now)) spent[t.category || 'Other'] = (spent[t.category || 'Other'] || 0) + units(t.amount);
  return { balance: sum(all, t => sign(t) * units(t.amount)), months, categories: Object.entries(spent).sort((a, b) => b[1] - a[1]), recent: [...all].filter(t => t.kind !== 'starting').sort((a, b) => b.date - a.date) };
}
