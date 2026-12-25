// Invented data in the format of a backup, for the design and the tests. Nothing here belongs to anyone.
function demoDocument(now) {
  const day = 86400, t0 = new Date(now); t0.setHours(0, 0, 0, 0);
  const at = (d, h = 12, m = 0) => { const x = new Date(t0); x.setDate(x.getDate() + d); x.setHours(h, m); return x.getTime() / 1000 - 978307200; };
  let n = 0; const id = () => `00000000-0000-4000-8000-${String(++n).padStart(12, '0')}`;
  const task = (title, due, o = {}) => ({ id: id(), title, notes: '', priority: 1, isCompleted: false, dueDate: due == null ? undefined : at(due), createdAt: at(-9), category: '', ...o });
  const act = (title, d, h, m, minutes, category, o = {}) => ({ id: id(), title, notes: '', category, priority: 1, start: at(d, h, m), end: at(d, h, m) + minutes * 60, isCompleted: d < 0, ...o });
  const tx = (kind, amount, category, notes, d) => ({ id: id(), kind, amount: String(amount), currency: 'TZS', category, notes, date: at(d) });
  const movie = (tmdbID, title, year, o = {}) => ({ id: id(), tmdbID, title, year, addedAt: at(-20), isWatchlisted: false, isFavourite: false, review: '', viewings: [], ...o });
  const entry = (d, h, mood, text, prompt, o = {}) => ({ id: id(), date: at(d, h, 20), text, prompt, mood, isFavourite: false, media: [], ...o });
  const note = (title, body, category, d, o = {}) => ({ id: id(), title, body, category, tags: '', isFavourite: false, createdAt: at(d), updatedAt: at(d), related: [], attachments: [], ...o });
  const months = [[-150, 1180000, 870000], [-120, 1180000, 940000], [-90, 1250000, 760000], [-60, 1250000, 905000], [-30, 1310000, 1010000]];
  const subject = id();
  return {
    format: 'com.anodomino.anolife.backup', version: 12, createdAt: now.getTime() / 1000 - 978307200 - 900, appVersion: '0.13.0',
    settings: { displayName: 'Neema', appearance: 'system', currency: 'TZS', palette: 'domino', hiddenQuotes: [quoteOfTheDay(addDays(now, 1))[0]] },
    tasks: [task('Send the quarterly report', 0, { priority: 2, reminderAt: at(0, 16, 30) }), task('Buy a birthday gift for Asha', 1), task('Renew the library card', -1), task('Water the garden', 0, { recurrence: 'daily/1' }),
      task('Book the bus to Iringa', 3), task('Read chapter four', null), task('Pay the electricity', 0, { isCompleted: true, completedAt: at(0, 8) })],
    activities: [act('Morning run', -4, 6, 30, 45, 'Health'), act('Team meeting', -4, 9, 0, 60, 'Work'), act('Swahili lesson', -3, 17, 0, 60, 'Study'), act('Choir practice', -2, 18, 30, 90, 'Church'), act('Dentist', -1, 10, 0, 45, 'Health'),
      act('Morning run', 0, 6, 30, 45, 'Health', { isCompleted: true }), act('Write the report', 0, 9, 0, 150, 'Work', { priority: 2 }), act('Lunch with Juma', 0, 13, 0, 60, 'Personal'), act('Movie night', 0, 20, 0, 120, 'Personal'),
      act('Market', 1, 9, 30, 75, 'Home'), act('Family visit', 1, 14, 0, 180, 'Personal'), act('Mass', 2, 9, 0, 90, 'Church'), act('Plan the week', 2, 17, 0, 45, 'Home')],
    goals: [{ id: id(), title: 'Read 12 books', notes: '', category: 'Study', targetDate: at(6), remindsOnTargetDate: false, milestones: [1, 2, 3, 4, 5].map((p, i) => ({ id: id(), title: `Book ${p + 7}`, position: i, completedAt: i < 4 ? at(-30) : undefined })) },
      { id: id(), title: 'Run ten kilometres', notes: '', category: 'Health', targetDate: at(60), remindsOnTargetDate: false, milestones: [3, 5, 8, 10].map((k, i) => ({ id: id(), title: `${k} km`, position: i, completedAt: i < 2 ? at(-10) : undefined })) }],
    money: { transactions: [tx('opening', 640000, '', 'Start', -170), ...months.flatMap(([d, i, e]) => [tx('income', i, 'Salary', '', d), tx('expense', e * .4, 'Rent', '', d), tx('expense', e * .35, 'Food', '', d), tx('expense', e * .25, 'Transport', '', d)]),
        tx('income', 1310000, 'Salary', 'December', -20), tx('expense', 350000, 'Rent', 'December', -19), tx('expense', 186500, 'Food', 'Market', -6), tx('expense', 64000, 'Transport', 'Fuel', -4), tx('expense', 92000, 'Gifts', 'Christmas', -3),
        tx('expense', 48500, 'Food', 'Bakery and fruit', -1), tx('expense', 35000, 'Health', 'Pharmacy', -1), tx('income', 120000, 'Extra work', 'Translation', -2)],
      repeating: [{ id: id(), kind: 'expense', amount: '45000', currency: 'TZS', category: 'Home', notes: 'Internet', rule: 'monthly/1/28', nextDate: at(3), reminds: true }], budgets: [{ id: id(), category: 'Food', amount: '300000', currency: 'TZS' }, { id: id(), category: 'Transport', amount: '90000', currency: 'TZS' }],
      savings: [{ id: id(), title: 'New laptop', target: '1800000', currency: 'TZS', contributions: [{ id: id(), amount: '1080000', date: at(-40) }] }], investments: [{ id: id(), name: 'Treasury bond', category: 'Bonds', cost: '400000', value: '430000', returns: '18000', currency: 'TZS', purchasedAt: at(-100), valuedAt: at(-5), paidFromBalance: true, notes: '' }],
      loans: [{ id: id(), direction: 'lent', person: 'Juma', amount: '150000', currency: 'TZS', startedAt: at(-40), dueAt: at(9), interestKind: 'yearly', interestPercent: '12.5', affectsBalance: true, remindDaysBefore: 1, notes: '', repayments: [{ id: id(), amount: '60000', date: at(-10) }] }] },
    mind: { subjects: [{ id: subject, title: 'Biology', notes: '', objectives: [], sessions: [{ id: id(), startedAt: at(-1), minutes: 40, notes: '' }] }],
      notes: [note('How photosynthesis works', 'Plants turn light, water and carbon dioxide into sugar and oxygen.\n\nIt happens in the chloroplasts, in two parts. In the light reactions, chlorophyll catches light and splits water. Then the Calvin cycle builds sugar from carbon dioxide, without needing light directly.\n\nTo remember: light makes the energy, the cycle spends it.', 'Biology', 0, { isFavourite: true }),
        note('Ideas for the garden', 'Beans beside the wall. Move the tomatoes, they need more sun.', 'Home', -2), note('What makes a good question', 'It is short, it is open, and I do not know the answer yet.', 'Work', -5), note('Packing list for Iringa', 'Jacket, charger, the book for Asha.', 'Travel', -7)],
      cards: ['Mitochondrion|The part of a cell that releases energy', 'Reluctant|Not willing at first', 'Osmosis|Water moving through a membrane'].map(x => ({ id: id(), front: x.split('|')[0], back: x.split('|')[1], streak: 1, interval: 1, ease: 2500, dueAt: at(0, 1), subject, reviews: [{ id: id(), date: at(-1), rating: 2 }] })),
      quizzes: [], triviaAttempts: [] },
    library: { books: [{ id: id(), title: 'Biology, chapter 3', addedAt: at(-12), openedAt: at(0, 7), page: 40, pageCount: 212, marks: [
      { id: id(), kind: 'highlight', page: 40, color: 0, shape: [.1, .7, .8, .02], text: 'Cells do not keep large amounts of it; they make it again and again.', note: 'Learn this for the exam', createdAt: at(-1) },
      { id: id(), kind: 'pen', page: 40, color: 0, shape: [.2, .3, .4, .35], text: '', note: '', createdAt: at(-1) }, { id: id(), kind: 'bookmark', page: 57, color: 0, shape: [], text: '', note: '', createdAt: at(-1) }] },
      { id: id(), title: 'Swahili grammar', addedAt: at(-30), openedAt: at(-3), page: 60, pageCount: 98, marks: [] }] },
    cinema: { movies: [movie(-7, 'River Street', 2018, { episodes: [[1, 1], [1, 2], [1, 3], [2, 1], [2, 2], [2, 3], [2, 4]].map(([season, number]) => ({ season, number, date: at(-1), ...(season === 2 && number < 4 ? { stars: number === 2 ? 5 : 4 } : {}), ...(season === 2 && number === 2 ? { note: 'The best one yet' } : {}) })), isFinished: false }),
        movie(-9, 'The Long Rains', 2023, { episodes: [{ season: 1, number: 1, date: at(-6) }], isFinished: false }), movie(1, 'The Lighthouse Keeper', 2001, { isWatchlisted: true }), movie(2, 'Two Rivers', 2016, { isWatchlisted: true }),
        movie(3, 'Midnight Market', 2022, { isWatchlisted: true }), movie(4, 'Paper Boats', 2011, { isWatchlisted: true, isFavourite: true }), movie(5, 'The Long Road Home', 2009, { stars: 5, isFavourite: true, viewings: [{ id: id(), date: at(-12) }], review: 'Slow, and worth every minute.' }),
        movie(6, 'Salt and Honey', 2019, { stars: 4, viewings: [{ id: id(), date: at(-26) }] }), movie(8, 'North of Tomorrow', 2024, { stars: 3, viewings: [{ id: id(), date: at(-41) }] })],
      collections: [], nights: [{ id: id(), title: 'Movie night', date: at(0, 20), reminds: true, candidates: [] }] },
    faith: { entries: [{ id: id(), kind: 'intention', title: 'For the exam of my sister', text: '', source: '', date: at(-3) }],
      practices: [['Morning prayer', 127, 390], ['Read a chapter', 127, null], ['Rosary', 34, 1200]].map(([title, weekdays, reminderMinute], i) => ({ id: id(), title, weekdays, reminderMinute, doneDays: [-6, -5, -4, -3, -2, -1, 0].filter(d => !i || (d + i) % 3).map(d => at(d)) })) },
    diary: { entries: [entry(0, 7, 5, 'The street was quiet and everything smelled of bread. We sat outside before anyone else was awake.', 'What was the first good thing today?', { place: { name: 'Mbeya', latitude: 0, longitude: 0 } }),
        entry(-1, 21, 4, 'Finished the last page of the report. Asha called, and we laughed about the goat again.', 'Which one mattered most?'), entry(-3, 20, 3, 'Long day. The rain came just when the washing was dry.', ''), entry(-4, 22, 5, 'Ran five kilometres without stopping!', 'What surprised you?', { isFavourite: true }), entry(-7, 19, 4, 'Tea with grandmother. She told the story of the river.', 'Who did you listen to today?')] },
  };
}
