(function () {
  'use strict';
  const config = window.FP_CONFIG;
  const source = fpDecode(config.source);
  const $ = (id) => document.getElementById(id);
  const esc = FPLatex.escapeHTML;

  function buildSource() {
    const container = $('source');
    if (container.dataset.ready) return;
    container.dataset.ready = '1';
    let lines = 0;
    for (let i = 0; i < source.length; i++) if (source.charCodeAt(i) === 10) lines++;
    if (!source.endsWith('\n')) lines++;
    const gutter = [];
    for (let k = 1; k <= Math.max(1, lines); k++) gutter.push(k);
    const code = document.createElement('code');
    code.className = 'language-latex';
    code.textContent = source;
    container.innerHTML = '<div class="gutter">' + gutter.join('\n') + '</div><pre></pre>';
    container.querySelector('pre').appendChild(code);
    if (window.hljs && source.length < 512 * 1024) hljs.highlightElement(code);
  }

  function setMode(mode) {
    document.querySelectorAll('.tabs button').forEach(b => b.classList.toggle('active', b.dataset.mode === mode));
    ['document', 'source', 'references'].forEach(id => { const el = $(id); if (el) el.classList.toggle('hidden', id !== mode); });
    const info = $('info'); if (info) info.classList.toggle('hidden', mode !== 'document');
    if (mode === 'source') buildSource();
    window.scrollTo(0, 0);
  }

  function renderDocument() {
    const result = FPLatex.render(source);
    $('document').innerHTML = result.html || '<p class="empty">This file has no printable content.</p>';
    if (window.hljs) {
      hljs.configure({ ignoreUnescapedHTML: true });
      document.querySelectorAll('#document pre code[class*="language-"]').forEach(block => {
        const lang = Array.from(block.classList).find(c => c.startsWith('language-')).slice(9);
        if (hljs.getLanguage(lang)) hljs.highlightElement(block);
      });
    }
    const meta = result.meta;
    const s = result.stats;
    const chips = [];
    if (meta.documentClass) chips.push('<span class="chip cls">' + esc(meta.documentClass) + (meta.classOptions && meta.classOptions.length ? ' [' + esc(meta.classOptions.join(', ')) + ']' : '') + '</span>');
    const counts = [[s.sections, 'section'], [s.equations, 'equation'], [s.figures, 'figure'], [s.tables, 'table'], [s.citedKeys, 'cited work'], [s.footnotes, 'footnote']];
    counts.forEach(([value, label]) => { if (value) chips.push('<span class="chip">' + value + ' ' + label + (value === 1 ? '' : 's') + '</span>'); });
    if (meta.packages && meta.packages.length) chips.push('<span class="chip" title="' + esc(meta.packages.join(', ')) + '">' + meta.packages.length + ' package' + (meta.packages.length === 1 ? '' : 's') + '</span>');
    if (s.inputs.length) chips.push('<span class="chip" title="' + esc(s.inputs.join(', ')) + '">' + s.inputs.length + ' included file' + (s.inputs.length === 1 ? '' : 's') + '</span>');
    $('info').innerHTML = chips.join('');
    $('stats').textContent = s.words.toLocaleString() + ' words · ~' + Math.max(1, Math.round(s.words / 230)) + ' min read';
  }

  function renderBibliography() {
    const entries = FPLatex.parseBib(source).map(e => Object.assign(FPLatex.formatBibEntry(e), { index: e.index }));
    const byType = {};
    entries.forEach(e => { byType[e.type] = (byType[e.type] || 0) + 1; });
    const typeSummary = Object.keys(byType).sort((a, b) => byType[b] - byType[a]).map(t => byType[t] + ' ' + t).join(' · ');
    $('stats').textContent = entries.length + ' entr' + (entries.length === 1 ? 'y' : 'ies');
    const root = $('references');
    root.innerHTML = '<div class="bib"><div class="bib-tools"><input id="q" type="search" placeholder="Filter by author, title, key…"><select id="sort"><option value="file">File order</option><option value="author">Author</option><option value="year">Year (newest)</option><option value="key">Key</option></select><span id="count"></span><span>' + esc(typeSummary) + '</span></div><div id="entries"></div></div>';
    const strip = (html) => html.replace(/<[^>]+>/g, '');
    const searchable = entries.map(e => (e.key + ' ' + strip(e.authors) + ' ' + strip(e.title) + ' ' + strip(e.venue) + ' ' + e.year + ' ' + e.keywords).toLowerCase());
    function draw() {
      const q = $('q').value.trim().toLowerCase();
      const sort = $('sort').value;
      let list = entries.filter((e, k) => !q || q.split(/\s+/).every(term => searchable[k].includes(term)));
      if (sort === 'author') list = list.slice().sort((a, b) => a.firstAuthor.localeCompare(b.firstAuthor) || (a.year || '').localeCompare(b.year || ''));
      if (sort === 'year') list = list.slice().sort((a, b) => (b.year || '').localeCompare(a.year || '') || a.firstAuthor.localeCompare(b.firstAuthor));
      if (sort === 'key') list = list.slice().sort((a, b) => a.key.localeCompare(b.key));
      $('count').textContent = list.length === entries.length ? '' : list.length + ' shown';
      $('entries').innerHTML = list.length ? list.map(e => {
        const links = [];
        if (e.doi) links.push('<a href="https://doi.org/' + esc(e.doi) + '">doi:' + esc(e.doi) + '</a>');
        if (e.url && /^https?:/i.test(e.url)) links.push('<a href="' + esc(e.url) + '">' + esc(e.url.replace(/^https?:\/\//, '').slice(0, 60)) + '</a>');
        return '<div class="entry"><div class="top"><span class="type">' + esc(e.type) + '</span><span class="key">' + esc(e.key) + '</span><span class="year">' + esc(e.year) + '</span></div>' +
          (e.title ? '<div class="title">' + e.title + '</div>' : '') +
          (e.authors ? '<div class="authors">' + e.authors + '</div>' : '') +
          (e.venue || e.details ? '<div class="venue">' + e.venue + (e.details ? (e.venue ? ', ' : '') + e.details : '') + '</div>' : '') +
          (links.length ? '<div class="links">' + links.join('') + '</div>' : '') +
          (e.abstract ? '<details><summary>Abstract</summary>' + e.abstract + '</details>' : '') +
          '</div>';
      }).join('') : '<div class="empty">' + (entries.length ? 'No matching entries' : 'No BibTeX entries found') + '</div>';
    }
    $('q').addEventListener('input', draw);
    $('sort').addEventListener('change', draw);
    draw();
  }

  document.querySelectorAll('.tabs button').forEach(b => b.addEventListener('click', () => setMode(b.dataset.mode)));
  try {
    if (config.kind === 'bib') { renderBibliography(); setMode('references'); }
    else if (config.kind === 'tex') { renderDocument(); setMode('document'); }
    else { setMode('source'); }
  } catch (e) {
    const fallback = $('document') || $('references');
    if (fallback) fallback.innerHTML = '<div class="empty">This file could not be rendered (' + esc(e.message) + '). The source view still works.</div>';
    setMode('source');
  }
})();
