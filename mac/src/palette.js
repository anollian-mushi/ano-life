// The same colours as ios/AnoLifeShared/Palette.swift. Change both together.
const NIGHT = 0x0D0930, NAVY = 0x130E43;
const PALETTES = [
  { id: 'domino', name: 'Domino', ink: NAVY, glass: [0x23309A, 0x3A4FC4, 0x43329E, 0x8A2B52, 0xB4506F, 0xE5941F, 0xF0C066, 0x23706F, 0x4A9A93, 0x221A66, 0xC4672C],
    home: 0x2E2590, faith: 0x5A3AA8, funds: [0xE8992A, 0xF0B053, 0xD78717], cinema: [0xC4524A, 0x97233F, 0x210B1E], day: [0x2B4AA0, 0x5478C6, 0xEDB47C],
    diary: [0xCC6552, 0xB2436A, 0x6C3C9C], mind: [0x1E665F, 0x3F968C], gold: 0xE8A030 },
  { id: 'cathedral', name: 'Cathedral', ink: NAVY, glass: [0x1B3FD6, 0x2F6BFF, 0x7A1FD1, 0xC4123F, 0xF0356B, 0xF7A51C, 0xFFD24A, 0x0C9A6B, 0x12C2A0, 0x3B1FA8, 0xE8491D],
    home: 0x2E2590, faith: 0x7A1FD1, funds: [0xF59B1B, 0xFFB545, 0xE07F0A], cinema: [0xF2523A, 0xD8113C, 0x3A0517], day: [0x1E50E6, 0x3F83EE, 0xFFC987],
    diary: [0xEE5F40, 0xDB2F68, 0x9324BD], mind: [0x067A68, 0x12C2A0], gold: 0xF7A51C },
  { id: 'zanzibar', name: 'Zanzibar', ink: 0x12324A, glass: [0x0F6FA8, 0x2BA3C9, 0x3C5FB8, 0xE0605E, 0xF58E7C, 0xF3B24C, 0xFBDD93, 0x0D8C84, 0x4CC7B8, 0x17458A, 0xEE7D4F],
    home: 0x0C6C9C, faith: 0x3C5FB8, funds: [0xF4BC5A, 0xF9D187, 0xE6A53A], cinema: [0xE36B4C, 0xBE4260, 0x26132F], day: [0x0A6C9A, 0x1F87AC, 0xF6C88E],
    diary: [0xD66B57, 0xBC4976, 0x5263BC], mind: [0x0B7A78, 0x46C2B2], gold: 0xF3B24C },
  { id: 'kilimanjaro', name: 'Kilimanjaro', ink: 0x232A4D, glass: [0x4A66A8, 0x7F9BD1, 0x6B5CA5, 0xA8577C, 0xCF8AA3, 0xE9A06B, 0xF6D3AE, 0x4E857F, 0x8DBDB3, 0x3B4377, 0xC97B62],
    home: 0x4A5A9C, faith: 0x6B5CA5, funds: [0xF0B48A, 0xF6CBAC, 0xE39E70], cinema: [0xBE6B80, 0x7F4A7E, 0x1A1730], day: [0x4562A4, 0x6A86C0, 0xEDBBA0],
    diary: [0xBC7466, 0x935C8A, 0x545390], mind: [0x477871, 0x8DBDB3], gold: 0xEBA873 },
  { id: 'midnight', name: 'Midnight', ink: 0xFFB02E, glass: [0x1C2F8F, 0x2C4DC4, 0x4B22A0, 0x7D1642, 0xB02A5B, 0xC97E16, 0xE8B04A, 0x0B5C50, 0x15897A, 0x1D1465, 0x9C3E19],
    home: 0x3A2FB5, faith: 0x4B22A0, funds: [0x17114A, 0x221A66, 0x0F0B36], cinema: [0x8E2536, 0x4F0E2C, 0x0E0510], day: [0x0C1650, 0x2F3492, 0xD07A48],
    diary: [0x6B2352, 0x42164F, 0x1A1147], mind: [0x07332F, 0x0F5A50], gold: 0xF5A524, alwaysDark: true },
];
const hex = v => '#' + v.toString(16).padStart(6, '0');
const mix = (a, b, t) => [16, 8, 0].reduce((r, s) => r | Math.round(((a >> s) & 255) * (1 - t) + ((b >> s) & 255) * t) << s, 0);
const zipMix = (list, parts) => list.map((v, i) => mix(v, NIGHT, parts[i]));

function adapted(id, wantsDark) {
  const base = PALETTES.find(p => p.id === id) || PALETTES[0], dark = wantsDark || !!base.alwaysDark;
  let p = base;
  if (dark && !base.alwaysDark) {
    p = { ...base, ink: base.funds[0], funds: [0x1C1558, 0x2A2078, 0x130E43], day: zipMix(base.day, [.55, .5, .3]), mind: zipMix(base.mind, [.5, .5]),
          diary: zipMix(base.diary, [.45, .45, .45]), cinema: zipMix(base.cinema, [.4, .45, .35]) };
  }
  const plain = { home: base.home, day: base.day[0], funds: base.ink, mind: base.mind[0], cinema: base.cinema[1], faith: base.faith, diary: base.diary[1] };
  const accent = Object.fromEntries(Object.entries(plain).map(([k, v]) => [k, !dark ? v : k === 'funds' ? base.gold : mix(v, 0xFFFFFF, .55)]));
  return { ...p, dark, accent, fill: plain };
}
