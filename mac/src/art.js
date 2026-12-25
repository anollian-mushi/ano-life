// The rose window, drawn like RoseWindow in Palette.swift: the same name gives the same window.
function roseSeed(name) {
  const letters = [...name.toLowerCase()].filter(c => /\p{L}/u.test(c));
  return letters.length ? letters.reduce((s, c) => (s * 31 + c.codePointAt(0)) % 2147483646, 7) + 1 : 7;
}
function rosePieces(name) {
  let seed = roseSeed(name);
  const random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
  const rings = [0, 34, 78, 128, 186, 252, 330, 420, 540, 680];
  const patterns = [[6, 5], [3, 4], [1, 0], [5, 2, 3], [7, 8], [6, 0, 9], [2, 3, 0, 1], [3, 0, 1, 2], [0, 1, 2, 3]], pieces = [];
  for (let ring = patterns.length - 1; ring >= 0; ring--) {
    const count = ring === 0 ? 8 : ring < 3 ? 16 : ring < 5 ? 24 : 32, step = 2 * Math.PI / count;
    for (let i = 0; i < count; i++) {
      const start = i * step + (ring % 2 ? step / 2 : 0), odd = random() < .2, other = Math.floor(random() * 11), opacity = .78 + random() * .22;
      const jewel = ring > 2 && random() > .45 ? 3 + random() * 5 : 0;
      pieces.push({ inner: rings[ring], outer: rings[ring + 1], start, end: start + step, color: odd ? other : patterns[ring][i % patterns[ring].length], opacity, jewel });
    }
  }
  return pieces;
}
function drawRose(ctx, w, h, { glass, x, y, scale, name }) {
  const lead = '#0b0833', reach = Math.hypot(Math.max(x, w - x), Math.max(y, h - y));
  ctx.fillStyle = lead; ctx.fillRect(0, 0, w, h);
  for (const p of rosePieces(name)) {
    if (p.inner * scale > reach) continue;
    const at = (r, a) => [x + r * scale * Math.cos(a), y + r * scale * Math.sin(a)], m = (p.start + p.end) / 2;
    ctx.beginPath(); ctx.moveTo(...at(p.inner, p.start)); ctx.lineTo(...at(p.inner, p.end)); ctx.lineTo(...at(p.outer * .93, p.end));
    ctx.quadraticCurveTo(...at(p.outer, (m + p.end) / 2), ...at(p.outer * 1.03, m)); ctx.quadraticCurveTo(...at(p.outer, (m + p.start) / 2), ...at(p.outer * .93, p.start));
    ctx.closePath(); ctx.globalAlpha = p.opacity; ctx.fillStyle = hex(glass[p.color % glass.length]); ctx.fill(); ctx.globalAlpha = 1;
    ctx.strokeStyle = lead; ctx.lineWidth = Math.max(.8, 3 * scale); ctx.stroke();
    if (p.jewel) {
      ctx.beginPath(); ctx.arc(...at((p.inner + p.outer) / 2, m), p.jewel * scale, 0, 7); ctx.globalAlpha = .75; ctx.fillStyle = '#ffe9a8'; ctx.fill(); ctx.globalAlpha = 1;
      ctx.lineWidth = 2 * scale; ctx.stroke();
    }
  }
  ctx.beginPath(); ctx.arc(x, y, 12 * scale, 0, 7); ctx.fillStyle = '#fff3c4'; ctx.fill();
}

// What is painted behind the top of a section, in the shape of the pinched domino.
const ART = {
  home: rose, faith: rose,
  day(ctx, w, h, p, o) {
    fill(ctx, w, h, [p.day[0], p.day[1], p.day[2]], [.15, .8, 1], 0, 0, w, h * 1.6);
    const from = [-10, h * .8], bend = [w * .5, -h * .75], to = [w + 10, h * .7];
    ctx.beginPath(); ctx.moveTo(...from); ctx.quadraticCurveTo(...bend, ...to); ctx.setLineDash([2, 10]); ctx.lineCap = 'round'; ctx.lineWidth = 2; ctx.strokeStyle = 'rgba(255,255,255,.45)'; ctx.stroke(); ctx.setLineDash([]);
    const hour = o.now.getHours() + o.now.getMinutes() / 60, night = hour < 6 || hour >= 18, t = .1 + .8 * (night ? (hour >= 18 ? hour - 18 : hour + 6) : hour - 6) / 12;
    const c = i => (1 - t) ** 2 * from[i] + 2 * t * (1 - t) * bend[i] + t * t * to[i], X = c(0), Y = Math.max(58, c(1));
    dot(ctx, X, Y, 46, 'rgba(255,233,168,.28)'); dot(ctx, X, Y, night ? 23 : 29, '#fff3c4'); if (night) dot(ctx, X + 8, Y - 7, 6, '#e3d9ae');
  },
  funds(ctx, w, h, p) {
    fill(ctx, w, h, [p.funds[0], p.funds[0]]);
    band(ctx, [[w * .44, 0], [w * .54, 0], [w * .36, h], [w * .26, h]], p.funds[1], .55); band(ctx, [[w, h * .1], [w, h * .7], [w * .9, h], [w * .76, h]], p.funds[2], .55);
  },
  mind(ctx, w, h, p) { fill(ctx, w, h, [p.mind[0], p.mind[0]]); dot(ctx, 40, h * .5, 210, rgba(p.mind[1], .3)); dot(ctx, w * .95, h * .95, 230, rgba(p.gold, .16)); },
  diary(ctx, w, h, p) { fill(ctx, w, h, p.diary, [0, .55, 1], 0, 0, w, h); dot(ctx, w * .86, h * .3, 190, rgba(p.gold, .14)); dot(ctx, w * .06, h, 170, rgba(p.diary[2], .3)); },
  cinema(ctx, w, h, p) {
    fill(ctx, w, h, p.cinema, [0, .5, 1], 0, 0, 0, h);
    const x = w * .74, y = h * .43, k = h / 430;
    dot(ctx, x, y, 170 * k, 'rgba(255,217,138,.16)'); dot(ctx, x, y, 122 * k, '#ffd98a');
    band(ctx, [[x + 18 * k, y - 4], [w + 60, y - 120 * k], [w + 60, y + 50 * k]], 0xFFF3C4, .4); band(ctx, [[x - 18 * k, y - 4], [w * .24, y - 90 * k], [w * .24, y + 60 * k]], 0xFFF3C4, .2);
    const sea = (top, tint) => { ctx.beginPath(); ctx.moveTo(0, h); ctx.lineTo(0, top); for (let i = 0; i < w; i += 160) ctx.quadraticCurveTo(i + 80, top + (i / 160 % 2 ? 22 : -22), i + 160, top); ctx.lineTo(w, h); ctx.fillStyle = hex(mix(p.cinema[2], p.cinema[1], tint)); ctx.fill(); };
    sea(h * .74, .45);
    band(ctx, [[x - 15 * k, y + 22 * k], [x + 15 * k, y + 22 * k], [x + 30 * k, y + 190 * k], [x - 30 * k, y + 190 * k]], 0xFFFFFF, 1);
    band(ctx, [[x - 18 * k, y + 52 * k], [x + 18 * k, y + 52 * k], [x + 21 * k, y + 84 * k], [x - 21 * k, y + 84 * k]], p.cinema[1], 1);
    band(ctx, [[x - 24 * k, y + 116 * k], [x + 24 * k, y + 116 * k], [x + 27 * k, y + 148 * k], [x - 27 * k, y + 148 * k]], p.cinema[1], 1);
    band(ctx, [[x - 18 * k, y - 12 * k], [x + 18 * k, y - 12 * k], [x + 18 * k, y + 23 * k], [x - 18 * k, y + 23 * k]], NAVY, 1); band(ctx, [[x - 23 * k, y - 12 * k], [x, y - 36 * k], [x + 23 * k, y - 12 * k]], NAVY, 1);
    sea(h * .87, .2);
    fill(ctx, w, h, null, [0, .72, 1], 0, 0, 0, h, [rgba(p.cinema[2], 0), rgba(p.cinema[2], .15), rgba(p.cinema[2], 1)]);
    fill(ctx, w, h, null, [0, 1], 0, 0, w * .6, 0, [rgba(p.cinema[2], .75), rgba(p.cinema[2], 0)]);
  },
};
function rose(ctx, w, h, p, o) {
  drawRose(ctx, w, h, { glass: p.glass, x: w * .77, y: h * .46, scale: 1.02, name: o.name });
  const g = ctx.createRadialGradient(w * .77, h * .46, 0, w * .77, h * .46, 190); g.addColorStop(0, 'rgba(255,242,200,.5)'); g.addColorStop(1, 'rgba(255,242,200,0)'); ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
  fill(ctx, w, h, null, [0, .4, .66, 1], 0, 0, w, 0, [rgba(NIGHT, .97), rgba(NIGHT, .84), rgba(NIGHT, .12), rgba(NIGHT, .1)]);
}
const rgba = (v, a) => `rgba(${v >> 16 & 255},${v >> 8 & 255},${v & 255},${a})`;
function dot(ctx, x, y, r, color) { ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.fillStyle = color; ctx.fill(); }
function band(ctx, points, color, a) { ctx.beginPath(); points.forEach((q, i) => i ? ctx.lineTo(...q) : ctx.moveTo(...q)); ctx.closePath(); ctx.fillStyle = rgba(color, a); ctx.fill(); }
function fill(ctx, w, h, colors, stops, x0 = 0, y0 = 0, x1 = 0, y1 = h, css) {
  const list = css || colors.map(hex), g = ctx.createLinearGradient(x0, y0, x1, y1);
  list.forEach((c, i) => g.addColorStop(stops ? stops[i] : i / (list.length - 1), c)); ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
}
// The logo's edge: it rises towards the middle.
function hinge(w, h, rise = 40) {
  const top = h - rise, m = w / 2, r = 34;
  return `M0 0H${w}V${h - r}Q${w} ${h + 2} ${w - r - 6} ${h - 4}L${m + 60} ${top + 4}Q${m} ${top - 6} ${m - 60} ${top + 4}L${r + 6} ${h - 4}Q0 ${h + 2} 0 ${h - r}Z`;
}
function paintHero(canvas, section, palette, options) {
  const w = canvas.clientWidth, h = canvas.clientHeight, s = window.devicePixelRatio || 1;
  canvas.width = w * s; canvas.height = h * s;
  const ctx = canvas.getContext('2d'); ctx.scale(s, s); ctx.clip(new Path2D(hinge(w, h))); ART[section](ctx, w, h, palette, options);
}
