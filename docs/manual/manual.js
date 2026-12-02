// Type Proofing — user manual. Plain script, no dependencies.
(function () {
  'use strict';
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => Array.from(el.querySelectorAll(s));
  const el = (tag, attrs = {}, html = '') => {
    const n = document.createElement(tag);
    for (const k in attrs) n.setAttribute(k, attrs[k]);
    n.innerHTML = html;
    return n;
  };
  const esc = s => s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  // ---------- The proofs ----------
  // Sizes, columns and defaults are the app's own (ProofRegistry.swift).
  const PROOFS = [
    { k: 'filtered_character_set', n: 'Character Overview', g: 'latin', size: 78, cols: 1, on: true,
      what: 'Every character in the font, one page per category, set large and spaced apart so each glyph can be judged on its own.',
      text: 'The font’s own characters, by category: uppercase, lowercase, numbers &amp; symbols, punctuation and, if you tick it, accented letters. A category the font doesn’t have is skipped.',
      tip: '<b class="ui">Auto-size</b> picks, for each category, the largest size at which it fits on one page. Tracking is fixed at two thirds of the size.',
      v: ['charset_auto', 'Numbers &amp; Symbols with Auto-size on'] },
    { k: 'spacing_proof', n: 'Spacing Test', g: 'latin', size: 14, cols: 2, on: true,
      what: 'Each character between control characters, in the classic pattern <code>HHHAHOHAOAOO</code>. Lowercase sits between n and o, figures between 0 and 1, everything else between H and O.',
      text: 'The same categories as the Character Overview, a line per character.',
      tip: 'Kerning and ligatures are off, so you see sidebearings alone. The <code>kern</code> pill is locked off in this proof; <code>liga</code> can be switched back on.',
      v: ['spacing_lower', 'The Lowercase category'] },
    { k: 'basic_paragraph_large', n: 'Structured Text (Heading)', g: 'latin', size: 28, cols: 1, on: true,
      what: 'Running text at display size: the spelling alphabet, pangram sentences in mixed case, then capitals.',
      text: 'A built-in text when the font has the whole basic Latin alphabet. If letters are missing, the text is generated from the glyphs the font does have: for each letter a capitalised word and four lowercase words that contain it, then flowing paragraphs.',
      tip: 'The Text Generation settings only matter when the text is generated, that is, for fonts with an incomplete alphabet.' },
    { k: 'diacritic_words_large', n: 'Accented Words (Heading)', g: 'latin', size: 28, cols: 1, on: true,
      what: 'Every accented letter in the font, each followed by real words that use it.',
      text: 'A built-in dictionary of words from many languages, three words per accented letter. Letters the font doesn’t have are left out.' },
    { k: 'basic_paragraph_small', n: 'Structured Text (Text)', g: 'latin', size: 9, cols: 2, on: true,
      what: 'The same structured text at reading size, in two columns: mixed case, then all capitals.',
      text: 'Built-in for complete fonts, generated from the font’s glyphs otherwise, as in the heading version.',
      tip: 'Turn on <b class="ui">Hyphenation</b> with justified alignment to see the face in book-like setting.',
      v: ['justified_hyph', 'Justified and hyphenated, 10 pt in 3 columns'] },
    { k: 'paired_styles_paragraph_small', n: 'Style Pairing', g: 'latin', size: 9, cols: 2, on: true, more: '#pairing',
      what: 'Text that switches between two styles every few words, to judge how a Regular sits with its Bold or its Italic in running text.',
      text: 'Always generated from word lists. The pairs are found automatically, or you define mixes of two to four styles by hand.' },
    { k: 'generative_text_small', n: 'Auto-Generated Text', g: 'latin', size: 9, cols: 2, on: true, more: '#textgen',
      what: 'Paragraphs made from real word lists in 68 languages, using only the characters the font has.',
      text: 'Generated. You choose the language, how long sentences and paragraphs run, how common the words are and, if you like, a character to favour.',
      tip: 'The only proof with a <b class="ui">Paragraph</b> group: paragraph count, first-line indent and space between paragraphs.' },
    { k: 'diacritic_words_small', n: 'Accented Words (Text)', g: 'latin', size: 9, cols: 2, on: true,
      what: 'The accented-letter word list at reading size.',
      text: 'The same built-in dictionary as the heading version.' },
    { k: 'misc_paragraph_small', n: 'Practical Figures &amp; Punctuation', g: 'latin', size: 9, cols: 2, on: true,
      what: 'Long runs of figures, then the awkward things real text contains: e-mail addresses, file names, apostrophes and quotes, ¿questions?, hashtags, prices.',
      text: 'Built-in, and editable: the <b class="ui">Text</b> box in the settings holds it. Change it to use your own; <b class="ui">Reset</b> brings the built-in one back.' },
    { k: 'custom_text', n: 'Custom Text', g: 'compare', size: 16, cols: 1, on: true, more: '#custom',
      what: 'Your own text, plain or marked up with headings, styles, sizes, colours, features and breaks.',
      text: 'Typed, pasted, taken from a sample button or fetched from Wikipedia in almost any language.',
      tip: 'Set in every loaded style by default. Untick styles under <b class="ui">Fonts &amp; Styles</b>, or tick <b class="ui">Generate Once</b> to set it in a single font.' },
    { k: 'multi_style_comparison', n: 'Style Comparison', g: 'compare', size: 24, cols: 1, on: true, more: '#comparison',
      what: 'The same line in every style, stacked, so weights and widths can be compared letter for letter.',
      text: 'One block per ticked category, plus one per line of your own text. Needs at least two styles.',
      tip: '<b class="ui">Auto-size</b> finds one size at which the longest line still fits, in every style.' },
    { k: 'version_comparison', n: 'Version Comparison', g: 'compare', size: 18, cols: 1, on: false, more: '#version',
      what: 'An old version of a font in red under the new one in blue. Where outlines agree the text reads near-black; any difference shows as a red or blue fringe.',
      text: 'Generated, or your own. You choose the old font file in the proof’s settings.' },
    { k: 'substitution_overview', n: 'Substitution Overview', g: 'compare', size: 28, cols: 5, on: false, more: '#substitution',
      what: 'A table of the font’s OpenType substitutions: for each feature, every glyph it replaces and what it becomes.',
      text: 'Read from the font’s GSUB table. Stylistic sets carry the names the designer gave them.' },
    { k: 'ar_character_set', n: 'Ar Character Overview', g: 'arabic', size: 64, cols: 1, on: true,
      what: 'Every Arabic-script character in the font: each letter alone and then joined, followed by marks on a carrier, numerals, punctuation and symbols.',
      text: 'The font’s own Arabic-script characters. Marks sit on a dotted circle when the font has one, otherwise on a tatweel.' },
    { k: 'ar_ligatures', n: 'Ar Lam-Alef &amp; Ligatures', g: 'arabic', size: 28, cols: 1, on: true,
      what: 'The lam-alef combinations alone and joined, the words built on الله, and the letter pairs that fonts commonly ligate.',
      text: 'A systematic set, limited to what the font contains.' },
    { k: 'ar_paragraph_large', n: 'Ar Structured Text (Heading)', g: 'arabic', size: 28, cols: 1, on: true, more: '#arabic',
      what: 'A line for each letter of the alphabet: the letter, then real words with it at the start, in the middle and at the end.',
      text: 'Generated from Arabic word lists; the language can be changed to any of the 13 written in the Arabic script.',
      tip: 'Four words per position by default. Positions can be switched off one by one.' },
    { k: 'fa_paragraph_large', n: 'Fa Structured Text (Heading)', g: 'arabic', size: 28, cols: 1, on: true, more: '#arabic',
      what: 'The same structure with the Farsi alphabet and Farsi words.',
      text: 'Generated from Farsi word lists; the language can be changed.' },
    { k: 'ar_paragraph_small', n: 'Ar Structured Text (Text)', g: 'arabic', size: 9, cols: 1, on: true, more: '#arabic',
      what: 'The Arabic structured text at reading size, six words per position.',
      text: 'Generated from Arabic word lists; the language can be changed.' },
    { k: 'fa_paragraph_small', n: 'Fa Structured Text (Text)', g: 'arabic', size: 9, cols: 1, on: true, more: '#arabic',
      what: 'The Farsi structured text at reading size, six words per position.',
      text: 'Generated from Farsi word lists; the language can be changed.' },
    { k: 'ar_vocalization_paragraph_small', n: 'Ar Vowel Marks', g: 'arabic', size: 9, cols: 2, on: true,
      what: 'Fully vocalised Arabic, to check how marks sit on their letters and whether marks collide between lines.',
      text: 'Built-in, and editable in the <b class="ui">Text</b> box.' },
    { k: 'ar_mark_combinations', n: 'Ar Mark Combinations', g: 'arabic', size: 20, cols: 1, on: false,
      what: 'Every base letter with every mark: a systematic matrix for mark positioning.',
      text: 'Built from the letters and marks the font contains.',
      tip: 'Shown here with <b class="ui">Line Height</b> at 2.2. At the default 1.2, stacked marks run into the line above, so raise the line height when you use this proof.' },
    { k: 'ar_lat_mixed_paragraph_small', n: 'Ar-Latin Mixed', g: 'arabic', size: 9, cols: 2, on: true,
      what: 'Arabic and English in one setting, to balance the two scripts in weight and size and to see bidirectional text.',
      text: 'The preamble of the Universal Declaration of Human Rights in both languages. Built-in, and editable.' },
    { k: 'ar_numbers_small', n: 'Ar Numerals', g: 'arabic', size: 9, cols: 2, on: true,
      what: 'Arabic, Farsi and Urdu figures in runs and in dates.',
      text: 'Built-in, and editable.' },
    { k: 'ar_generative_paragraph_small', n: 'Ar All Combinations', g: 'arabic', size: 9, cols: 2, on: true, more: '#arabic',
      what: 'Dense text made of words chosen to cover each letter’s initial, medial, final and isolated shapes.',
      text: 'Generated from Arabic word lists; the language can be changed.' },
    { k: 'fa_generative_paragraph_small', n: 'Fa All Combinations', g: 'arabic', size: 9, cols: 2, on: true, more: '#arabic',
      what: 'The same coverage text in Farsi.',
      text: 'Generated from Farsi word lists; the language can be changed.' },
  ];
  const GROUPS = { latin: 'Latin', compare: 'Custom & comparison', arabic: 'Arabic script' };

  // Which settings a proof has (ProofEngine.swift and SettingsPanelView.swift).
  const has = (list, k) => list.split(' ').includes(k);
  const plain = 'filtered_character_set spacing_proof ar_character_set substitution_overview';
  const SETTINGS = [
    ['Size', () => true],
    ['Auto-size', k => has('filtered_character_set multi_style_comparison', k)],
    ['Line height, tracking', k => !has(plain, k)],
    ['Columns, gap', k => !has('filtered_character_set ar_character_set', k)],
    ['Alignment, direction', k => !has(plain, k)],
    ['Hyphenation', k => has('basic_paragraph_large basic_paragraph_small paired_styles_paragraph_small misc_paragraph_small generative_text_small', k)],
    ['Paragraph group', k => k === 'generative_text_small'],
    ['Text generation', k => has('basic_paragraph_large basic_paragraph_small paired_styles_paragraph_small generative_text_small version_comparison ar_paragraph_large fa_paragraph_large ar_paragraph_small fa_paragraph_small ar_generative_paragraph_small fa_generative_paragraph_small', k)],
    ['Categories', k => has('filtered_character_set spacing_proof multi_style_comparison', k)],
    ['Your own text', k => has('custom_text multi_style_comparison version_comparison misc_paragraph_small ar_vocalization_paragraph_small ar_lat_mixed_paragraph_small ar_numbers_small', k)],
    ['Style choice', k => has('custom_text multi_style_comparison paired_styles_paragraph_small', k)],
    ['OpenType features', k => k !== 'substitution_overview'],
  ];

  function buildCatalogue() {
    const host = $('#catalogue');
    if (!host) return;
    host.innerHTML = PROOFS.map(p => `
      <article class="proof" id="proof-${p.k}" data-g="${p.g}">
        <div class="page"><img loading="lazy" src="img/proofs/${p.k}.png" alt="First page of the ${p.n} proof, set in Litoral" data-cap="${p.n}"></div>
        <div class="text">
          <span class="label">${GROUPS[p.g]}</span>
          <h3>${p.n}</h3>
          <p class="what">${p.what}</p>
          <dl class="rows">
            <div><dt>Default</dt><dd>${p.size} pt · ${p.cols} ${p.cols === 1 ? 'column' : 'columns'} · ${p.on ? 'on' : 'off until you tick it'}</dd></div>
            <div><dt>Text</dt><dd>${p.text}</dd></div>
            <div><dt>Settings</dt><dd>${SETTINGS.filter(s => s[1](p.k)).map(s => s[0]).join(' · ')}</dd></div>
            ${p.tip ? `<div><dt>Note</dt><dd>${p.tip}</dd></div>` : ''}
            ${p.more ? `<div><dt>More</dt><dd><a href="${p.more}">Read the chapter</a></dd></div>` : ''}
          </dl>
          ${p.v ? `<figure class="fig also"><div class="fig-label"><span>${p.v[1]}</span></div><img loading="lazy" src="img/proofs/${p.v[0]}.png" alt="${p.n}: ${p.v[1]}" data-cap="${p.n}: ${p.v[1]}"></figure>` : ''}
        </div>
      </article>`).join('');

    const chips = $('#cat-chips'), count = $('#cat-count');
    const show = g => {
      let n = 0;
      $$('.proof', host).forEach(a => { const on = g === 'all' || a.dataset.g === g; a.hidden = !on; if (on) n++; });
      $$('button', chips).forEach(b => b.setAttribute('aria-pressed', b.dataset.g === g));
      count.textContent = n + (n === 1 ? ' proof' : ' proofs');
    };
    chips.addEventListener('click', e => { if (e.target.dataset.g) show(e.target.dataset.g); });
    show('all');

    const m = $('#matrix');
    if (m) {
      let rows = '';
      let last = '';
      PROOFS.forEach(p => {
        if (p.g !== last) { rows += `<tr class="grp"><td colspan="${SETTINGS.length + 1}">${GROUPS[p.g]}</td></tr>`; last = p.g; }
        rows += `<tr><td><a href="#proof-${p.k}">${p.n}</a></td>${SETTINGS.map(s => `<td>${s[1](p.k) ? '<i class="dot"></i>' : ''}</td>`).join('')}</tr>`;
      });
      m.innerHTML = `<thead><tr><th>Proof</th>${SETTINGS.map(s => `<th><span>${s[0]}</span></th>`).join('')}</tr></thead><tbody>${rows}</tbody>`;
    }
  }

  // ---------- Contents and scroll position ----------
  function buildToc() {
    const chapters = $$('.chapter[data-title]');
    const toc = $('#toc');
    chapters.forEach(c => {
      if (c.dataset.part) toc.append(el('div', { class: 'part' }, c.dataset.part));
      toc.append(el('a', { href: '#' + c.id }, c.dataset.title));
    });
    const links = $$('#toc a');
    const seen = new IntersectionObserver(entries => {
      entries.forEach(e => {
        if (!e.isIntersecting) return;
        links.forEach(a => a.classList.toggle('on', a.getAttribute('href') === '#' + e.target.id));
        const on = $('#toc a.on');
        if (on) on.scrollIntoView({ block: 'nearest' });
      });
    }, { rootMargin: '-20% 0px -70% 0px' });
    chapters.forEach(c => seen.observe(c));
    toc.addEventListener('click', () => $('.rail').classList.remove('open'));
  }

  // ---------- Search ----------
  function buildSearch() {
    const input = $('#q'), box = $('#results');
    const index = [];
    // Text nodes joined with spaces, so table cells and rows don't run together.
    const words = node => {
      const walk = document.createTreeWalker(node, NodeFilter.SHOW_TEXT), parts = [];
      while (walk.nextNode()) parts.push(walk.currentNode.nodeValue);
      return parts.join(' ').replace(/\s+/g, ' ').replace(/ ([.,;:)])/g, '$1');
    };
    $$('.chapter[data-title]').forEach(s => {
      if (s.id === 'proofs') return;
      index.push({ id: s.id, title: s.dataset.title, text: words(s) });
    });
    $$('.proof').forEach(p => index.push({ id: p.id, title: 'Proof · ' + $('h3', p).textContent, text: words($('.text', p)) }));
    const run = () => {
      const q = input.value.trim().toLowerCase();
      if (q.length < 2) { box.classList.remove('open'); return; }
      const terms = q.split(/\s+/);
      const hits = index.map(d => {
        const low = d.text.toLowerCase(), title = d.title.toLowerCase();
        if (!terms.every(t => low.includes(t) || title.includes(t))) return null;
        const at = Math.max(0, low.indexOf(terms[0]));
        const inTitle = terms.some(t => title.includes(t));
        return { d, at, score: (inTitle ? 0 : 1) };
      }).filter(Boolean).sort((a, b) => a.score - b.score).slice(0, 12);
      box.innerHTML = hits.length ? hits.map(h => {
        const from = Math.max(0, h.at - 40);
        let snip = esc((from ? '…' : '') + h.d.text.slice(from, h.at + 110) + '…');
        terms.forEach(t => { snip = snip.replace(new RegExp('(' + t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + ')', 'ig'), '<mark>$1</mark>'); });
        return `<a href="#${h.d.id}"><b>${esc(h.d.title)}</b>${snip}</a>`;
      }).join('') : '<div class="none">Nothing found.</div>';
      box.classList.add('open');
    };
    input.addEventListener('input', run);
    input.addEventListener('focus', run);
    input.addEventListener('keydown', e => {
      if (e.key === 'Escape') { input.value = ''; box.classList.remove('open'); input.blur(); }
      if (e.key === 'Enter') { const first = $('a', box); if (first) { first.click(); } }
    });
    box.addEventListener('click', e => {
      const a = e.target.closest('a');
      if (!a) return;
      const target = document.getElementById(a.getAttribute('href').slice(1));
      if (target && target.hidden) $('#cat-chips [data-g="all"]').click();
      box.classList.remove('open'); $('.rail').classList.remove('open');
    });
    document.addEventListener('click', e => { if (!e.target.closest('.search')) box.classList.remove('open'); });
    document.addEventListener('keydown', e => {
      if (e.key === '/' && !/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName)) { e.preventDefault(); input.focus(); }
    });
  }

  // ---------- Lightbox ----------
  function buildLightbox() {
    const box = $('#lightbox'), img = $('img', box), cap = $('p', box);
    document.addEventListener('click', e => {
      const t = e.target;
      if (t.tagName === 'IMG' && t.closest('.fig, .proof .page')) {
        img.src = t.dataset.full || t.currentSrc || t.src;
        cap.textContent = t.dataset.cap || t.alt || '';
        box.classList.add('open');
      } else if (t.closest('#lightbox')) box.classList.remove('open');
    });
    document.addEventListener('keydown', e => { if (e.key === 'Escape') box.classList.remove('open'); });
  }

  // ---------- Window anatomy ----------
  function buildAnatomy() {
    $$('.anatomy').forEach(a => {
      const zones = $$('.zone', a), items = $$('li', a);
      const pick = z => {
        zones.forEach(b => b.classList.toggle('on', b.dataset.z === z));
        items.forEach(li => li.classList.toggle('on', li.dataset.z === z));
      };
      zones.forEach(b => { b.addEventListener('mouseenter', () => pick(b.dataset.z)); b.addEventListener('click', () => pick(b.dataset.z)); });
      items.forEach(li => { li.addEventListener('mouseenter', () => pick(li.dataset.z)); $('button', li).addEventListener('click', () => pick(li.dataset.z)); });
      pick('1');
    });
  }

  // ---------- Markup playground ----------
  // The same grammar as MarkupParser.swift, drawn with the browser's fonts.
  const ESCAPABLE = '\\*#[]{}';
  function unescape(s) {
    let out = '';
    for (let i = 0; i < s.length; i++) {
      if (s[i] === '\\' && i + 1 < s.length && ESCAPABLE.includes(s[i + 1])) { out += s[++i]; } else out += s[i];
    }
    return out;
  }
  function parseAttrs(s) {
    const items = []; let cur = '', quote = '';
    for (const c of s) {
      if (quote) { if (c === quote) quote = ''; else cur += c; }
      else if (c === '"' || c === "'") quote = c;
      else if (c === ',') { items.push(cur); cur = ''; }
      else cur += c;
    }
    items.push(cur);
    const attrs = [];
    items.forEach(item => {
      const at = item.indexOf(':');
      if (at > 0) attrs.push([item.slice(0, at).trim(), item.slice(at + 1).trim()]);
      else if (attrs.length && item.trim()) attrs[attrs.length - 1][1] += ',' + item.trim();
    });
    return attrs;
  }
  function spanStyle(attrs) {
    const css = [], vary = [];
    attrs.forEach(([key, value]) => {
      const num = parseFloat(value);
      if (['wght', 'opsz', 'wdth', 'ital', 'slnt'].includes(key)) {
        if (isNaN(num)) return;
        vary.push(`"${key}" ${num}`);
        if (key === 'wght') css.push(`font-weight:${num}`);
        if (key === 'ital' && num >= 1) css.push('font-style:italic');
        if (key === 'slnt' && num !== 0) css.push('font-style:oblique');
      } else if (key === 'size' && !isNaN(num)) css.push(`font-size:${num}px;line-height:1.2`);
      else if (key === 'tracking' && !isNaN(num)) css.push(`letter-spacing:${num}px`);
      else if (key === 'color') { const hex = value.replace(/^#/, ''); if (/^([0-9a-f]{3}|[0-9a-f]{6})$/i.test(hex)) css.push(`color:#${hex}`); }
      else if (key === 'style') {
        if (/bold|black|heavy/i.test(value)) css.push('font-weight:700');
        if (/italic|oblique/i.test(value)) css.push('font-style:italic');
      } else if (key === 'feat') {
        css.push('font-feature-settings:' + value.split(',').map(t => t.trim()).filter(Boolean).map(t => t[0] === '-' ? `"${t.slice(1)}" 0` : `"${t}" 1`).join(','));
      }
    });
    if (vary.length) css.push('font-variation-settings:' + vary.join(','));
    return css.join(';');
  }
  function inline(line) {
    let out = '', i = 0, text = '';
    const flush = () => { out += esc(text); text = ''; };
    while (i < line.length) {
      const c = line[i];
      if (c === '\\' && i + 1 < line.length && ESCAPABLE.includes(line[i + 1])) { text += line[i + 1]; i += 2; continue; }
      if (c === '*') {
        let stars = 0; while (line[i + stars] === '*' && stars < 3) stars++;
        const mark = '*'.repeat(stars), end = line.indexOf(mark, i + stars);
        if (end > i + stars) {
          flush();
          const body = esc(line.slice(i + stars, end));
          out += stars === 1 ? `<i>${body}</i>` : stars === 2 ? `<b>${body}</b>` : `<b><i>${body}</i></b>`;
          i = end + stars; continue;
        }
      }
      if (c === '[') {
        const close = line.indexOf(']', i + 1);
        if (close > i + 1 && line[close + 1] === '{') {
          const brace = line.indexOf('}', close + 2);
          if (brace > close + 2) {
            flush();
            out += `<span style="${spanStyle(parseAttrs(line.slice(close + 2, brace)))}">${esc(line.slice(i + 1, close))}</span>`;
            i = brace + 1; continue;
          }
        }
      }
      text += c; i++;
    }
    flush();
    return out;
  }
  function renderMarkup(src, base) {
    const pages = [[[]]];
    src.split('\n').forEach(raw => {
      const line = raw.trim(), page = pages[pages.length - 1];
      if (line === '#pagebreak()') pages.push([[]]);
      else if (line === '#colbreak()') page.push([]);
      else {
        const col = page[page.length - 1];
        if (line.startsWith('## ')) col.push(`<div class="line" style="font-size:${Math.min(base * 1.8, 90)}px">${esc(unescape(line.slice(3)))}</div>`);
        else if (line.startsWith('# ')) col.push(`<div class="line" style="font-size:${Math.min(base * 2.5, 90)}px">${esc(unescape(line.slice(2)))}</div>`);
        else col.push(`<div class="line">${inline(raw)}</div>`);
      }
    });
    return pages.map(page => `<div class="pg" style="font-size:${base}px;grid-template-columns:repeat(${page.length},1fr)">${page.map(col => `<div>${col.join('')}</div>`).join('')}</div>`).join('');
  }
  function buildPlayground() {
    const src = $('#mk-src'), out = $('#mk-out'), size = $('#mk-size');
    if (!src) return;
    const samples = {
      basics: '# Specimen\n## Text sizes\nRegular with *italic*, **bold** and ***bold italic***.\n\nA backslash keeps a character literal: \\*not italic\\*.',
      spans: '## Attribute spans\n[Heavy]{wght:800} and [hairline]{wght:100} from one variable font.\n[Fractions 1/2 3/4]{feat:frac} and [tabular 0123]{feat:tnum}. A minus switches a feature off: [like this]{feat:-calt}.\n[Red at 24 pt]{size:24, color:#D00} [tracked]{tracking:3} [drawn for small sizes]{opsz:8}',
      breaks: '## First column\nText runs here until the break.\n#colbreak()\n## Second column\nA column break must sit on a line of its own.\n#pagebreak()\n# A new page\nSo must a page break.',
    };
    const draw = () => { out.innerHTML = renderMarkup(src.value, +size.value); };
    $$('[data-sample]').forEach(b => b.addEventListener('click', () => {
      src.value = samples[b.dataset.sample];
      $$('[data-sample]').forEach(x => x.setAttribute('aria-pressed', x === b));
      draw();
    }));
    src.addEventListener('input', draw);
    size.addEventListener('input', () => { $('#mk-size-out').textContent = size.value + ' pt'; draw(); });
    src.value = samples.basics;
    draw();
  }

  // ---------- Axis positions ----------
  function buildAxis() {
    const host = $('#axis');
    if (!host) return;
    const min = 100, max = 900, instances = [100, 200, 300, 400, 500, 600, 700, 800, 900];
    let values = [300, 400, 700], sel = 1;
    const x = v => (v - min) / (max - min) * 100;
    const draw = () => {
      host.innerHTML = '<div class="track"></div>' +
        instances.map(v => `<i class="tick" style="left:${x(v)}%"></i>`).join('') +
        values.map((v, i) => `<i class="handle${i === sel ? ' sel' : ''}" data-i="${i}" style="left:${x(v)}%"></i><span class="val" style="left:${x(v)}%">${Math.round(v)}</span>`).join('');
      const sorted = values.slice().sort((a, b) => a - b);
      $('#axis-values').textContent = 'wght  ' + sorted.map(Math.round).join(', ');
      $('#axis-minus').disabled = values.length < 2;
      $('#axis-samples').innerHTML = sorted.map(v => `<div style="font-weight:${Math.round(v)};font-variation-settings:'wght' ${Math.round(v)}">Hamburgefonstiv<span>wght=${Math.round(v)}</span></div>`).join('');
      const n = values.length;
      $('#axis-count').innerHTML = `${n} ${n === 1 ? 'position' : 'positions'} on this axis: every enabled proof is set <b>${n === 1 ? 'once' : n + ' times'}</b> for this font. A second axis with 2 positions would make it ${n * 2}.`;
    };
    $('#axis-plus').addEventListener('click', () => {
      const pts = [min, ...values.slice().sort((a, b) => a - b), max];
      let best = 0, at = min;
      for (let i = 0; i < pts.length - 1; i++) if (pts[i + 1] - pts[i] > best) { best = pts[i + 1] - pts[i]; at = (pts[i] + pts[i + 1]) / 2; }
      const snap = instances.find(v => Math.abs(v - at) <= (max - min) * 0.05 && !values.includes(v));
      values.push(snap !== undefined ? snap : at); sel = values.length - 1; draw();
    });
    $('#axis-minus').addEventListener('click', () => {
      if (values.length < 2) return;
      values.splice(sel >= 0 ? sel : values.length - 1, 1); sel = values.length - 1; draw();
    });
    let dragging = -1;
    const move = e => {
      if (dragging < 0) return;
      const r = host.getBoundingClientRect();
      values[dragging] = Math.round(Math.min(max, Math.max(min, min + (e.clientX - r.left) / r.width * (max - min))));
      draw();
    };
    host.addEventListener('pointerdown', e => {
      const r = host.getBoundingClientRect(), px = e.clientX - r.left;
      let near = -1, dist = 16;
      values.forEach((v, i) => { const d = Math.abs(x(v) / 100 * r.width - px); if (d < dist) { dist = d; near = i; } });
      sel = near; dragging = near; host.setPointerCapture(e.pointerId); draw();
    });
    host.addEventListener('pointermove', move);
    host.addEventListener('pointerup', () => { dragging = -1; });
    draw();
  }

  // ---------- Style pairing mix ----------
  function buildMix() {
    const out = $('#mix-out');
    if (!out) return;
    const words = 'The quick setting of a text face is judged in the company it keeps. A bold that shouts beside its regular, or an italic that looks a size smaller, only shows itself once the two share a line. So the proof switches style every few words and lets the eye catch what the outlines hide.'.split(' ');
    const a = $('#mix-a'), b = $('#mix-b'), kind = $('#mix-kind');
    const draw = () => {
      let seed = 12345;
      const rnd = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
      const wa = +a.value, wb = +b.value, total = wa + wb || 1;
      const style = kind.value === 'bold' ? 'font-weight:700' : 'font-style:italic';
      let html = '', i = 0;
      while (i < words.length) {
        const run = 1 + Math.floor(rnd() * 4);
        const second = wa + wb === 0 ? rnd() < 0.5 : rnd() * total >= wa;
        const chunk = esc(words.slice(i, i + run).join(' '));
        html += (second ? `<span style="${style}">${chunk}</span>` : chunk) + ' ';
        i += run;
      }
      out.innerHTML = html;
      $('#mix-a-out').textContent = Math.round((wa + wb === 0 ? 0.5 : wa / total) * 100) + '%';
      $('#mix-b-out').textContent = Math.round((wa + wb === 0 ? 0.5 : wb / total) * 100) + '%';
      $('#mix-b-name').textContent = kind.value === 'bold' ? 'Bold' : 'Italic';
    };
    [a, b, kind].forEach(n => n.addEventListener('input', draw));
    draw();
  }

  // ---------- Page formats ----------
  const FORMATS = { A4Landscape: [842, 595], A4Portrait: [595, 842], LetterLandscape: [792, 612], LetterPortrait: [612, 792], A3Landscape: [1190, 842], A3Portrait: [842, 1190], A5Landscape: [595, 420], A5Portrait: [420, 595], LegalLandscape: [1008, 612], LegalPortrait: [612, 1008], iPhoneLandscape: [844, 390], iPhonePortrait: [390, 844] };
  function buildPage() {
    const host = $('#page-svg');
    if (!host) return;
    const fmt = $('#pg-format'), cols = $('#pg-cols'), gap = $('#pg-gap');
    fmt.innerHTML = Object.keys(FORMATS).map(k => `<option>${k}</option>`).join('');
    const draw = () => {
      const [w, h] = FORMATS[fmt.value], n = +cols.value, g = +gap.value;
      const mx = 40, my = 50, cw = (w - 2 * mx - (n - 1) * g) / n;
      const pad = 34, vw = 1190 + pad * 2, vh = 1190 + pad * 2, ox = (vw - w) / 2, oy = (vh - h) / 2;
      let s = `<svg viewBox="${ox - pad} ${oy - pad} ${w + pad * 2} ${h + pad * 2}" role="img" aria-label="Page diagram">`;
      s += `<rect x="${ox}" y="${oy}" width="${w}" height="${h}" fill="#fff" stroke="currentColor"/>`;
      s += `<rect x="${ox + mx}" y="${oy + my}" width="${w - 2 * mx}" height="${h - 2 * my}" fill="none" stroke="#6100E0" stroke-dasharray="5 4"/>`;
      for (let i = 0; i < n; i++) {
        const x = ox + mx + i * (cw + g);
        if (cw > 0) s += `<rect x="${x}" y="${oy + my}" width="${cw}" height="${h - 2 * my}" fill="rgba(97,0,224,.1)" stroke="#6100E0"/>`;
        for (let y = oy + my + 16; y < oy + h - my - 6 && cw > 16; y += 13) s += `<line x1="${x + 5}" x2="${x + cw - 5 - (y % 5 === 0 ? cw * 0.3 : 0)}" y1="${y}" y2="${y}" stroke="#000" stroke-opacity=".28" stroke-width="2.5"/>`;
      }
      s += `<line x1="${ox + mx}" x2="${ox + mx + Math.min(300, w - 2 * mx - 30)}" y1="${oy + h - 30}" y2="${oy + h - 30}" stroke="#000" stroke-width="2.5"/>`;
      s += `<line x1="${ox + w - mx - 10}" x2="${ox + w - mx}" y1="${oy + h - 30}" y2="${oy + h - 30}" stroke="#000" stroke-width="2.5"/>`;
      s += `<text x="${ox + w / 2}" y="${oy - 12}" text-anchor="middle" style="font-size:${Math.max(14, w / 46)}px">${w} pt</text>`;
      s += `<text x="${ox - 12}" y="${oy + h / 2}" text-anchor="middle" transform="rotate(-90 ${ox - 12} ${oy + h / 2})" style="font-size:${Math.max(14, w / 46)}px">${h} pt</text>`;
      s += '</svg>';
      host.innerHTML = s;
      const mm = v => Math.round(v / 72 * 25.4);
      $('#pg-cols-out').textContent = n;
      $('#pg-gap-out').textContent = g + ' pt';
      $('#pg-facts').innerHTML = `
        <div><dt>Page</dt><dd>${w} × ${h} pt (${mm(w)} × ${mm(h)} mm)</dd></div>
        <div><dt>Text area</dt><dd>${w - 2 * mx} × ${h - 2 * my} pt</dd></div>
        <div><dt>Column width</dt><dd>${cw > 0 ? Math.round(cw * 10) / 10 + ' pt' : 'no room: fewer columns or a smaller gap'}</dd></div>`;
    };
    [fmt, cols, gap].forEach(n => n.addEventListener('input', draw));
    draw();
  }

  // ---------- Footer line ----------
  function buildFootline() {
    const help = $('#foot-help');
    if (!help) return;
    const spans = $$('.footline span');
    const pick = s => { spans.forEach(x => x.classList.toggle('on', x === s)); help.innerHTML = `<span class="label">${s.dataset.name}</span>${s.dataset.help}`; };
    spans.forEach(s => { s.addEventListener('mouseenter', () => pick(s)); s.addEventListener('click', () => pick(s)); });
    pick(spans[0]);
  }

  buildCatalogue();
  buildToc();
  $('#menu').addEventListener('click', () => $('.rail').classList.toggle('open'));
  buildSearch();
  buildLightbox();
  buildAnatomy();
  buildPlayground();
  buildAxis();
  buildMix();
  buildPage();
  buildFootline();
})();
