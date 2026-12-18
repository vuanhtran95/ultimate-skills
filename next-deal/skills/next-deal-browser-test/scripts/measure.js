// Layout probe for `agent-browser eval`.
// Usage (from the shell, after sourcing ab-helpers.sh):
//   measure '{"header":"header","card":"main [data-slot=card]","submit":"button[type=submit]"}'
// Targets: name -> CSS selector (first match is measured), in top-to-bottom
// order. For each it returns the box, the real gap to the previous target
// (measure gaps this way: margins in flex/grid layouts add up instead of
// collapsing) and the computed styles design checks usually need, colours in
// hex. `_page` says whether the page scrolls sideways at the current width.
(() => {
  const targets = __TARGETS__;
  // Tailwind v4 tokens compute to oklch(); paint one pixel to get sRGB hex.
  const ctx = Object.assign(document.createElement('canvas'), { width: 1, height: 1 })
    .getContext('2d', { willReadFrequently: true });
  const hex = c => {
    if (!c || c === 'transparent' || /^rgba\(0, 0, 0, 0\)$/.test(c)) return 'transparent';
    ctx.clearRect(0, 0, 1, 1);
    ctx.fillStyle = c;
    ctx.fillRect(0, 0, 1, 1);
    const [r, g, b, a] = ctx.getImageData(0, 0, 1, 1).data;
    const h = '#' + [r, g, b].map(x => x.toString(16).padStart(2, '0')).join('').toUpperCase();
    return a < 255 ? `${h} @${(a / 255).toFixed(2)} (${c})` : h;
  };
  const doc = document.documentElement;
  const out = {
    _page: {
      viewport: `${innerWidth}x${innerHeight}`,
      scrollWidth: doc.scrollWidth,
      sidewaysScroll: doc.scrollWidth > doc.clientWidth,
    },
  };
  let prev = null;
  for (const [name, sel] of Object.entries(targets)) {
    const el = document.querySelector(sel);
    if (!el) { out[name] = 'not found: ' + sel; continue; }
    const b = el.getBoundingClientRect();
    const s = getComputedStyle(el);
    out[name] = {
      box: { top: Math.round(b.top), left: Math.round(b.left), width: +b.width.toFixed(1), height: +b.height.toFixed(1) },
      gapFromPrevious: prev ? +(b.top - prev.bottom).toFixed(1) : null,
      pastRightEdge: b.right > doc.clientWidth,
      margin: s.margin,
      padding: s.padding,
      border: `${s.borderTopWidth} ${hex(s.borderTopColor)} / bottom ${s.borderBottomWidth} ${hex(s.borderBottomColor)}`,
      radius: s.borderTopLeftRadius,
      background: hex(s.backgroundColor),
      color: hex(s.color),
      font: `${s.fontSize} ${s.fontWeight} / ${s.lineHeight}`,
      display: s.display + (s.gap && s.gap !== 'normal' ? ` gap ${s.gap}` : ''),
      text: (el.textContent || '').trim().slice(0, 60),
    };
    prev = b;
  }
  return out;
})()
