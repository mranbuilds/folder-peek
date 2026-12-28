(function (root) {
  'use strict';

  const ACCENTS = { "'": '\u0301', '`': '\u0300', '^': '\u0302', '"': '\u0308', '~': '\u0303', '=': '\u0304', '.': '\u0307', 'c': '\u0327', 'v': '\u030C', 'H': '\u030B', 'r': '\u030A', 'u': '\u0306', 'k': '\u0328', 'd': '\u0323', 'b': '\u0331' };
  const SYMBOLS = {
    ss: 'ß', ae: 'æ', AE: 'Æ', oe: 'œ', OE: 'Œ', o: 'ø', O: 'Ø', l: 'ł', L: 'Ł', aa: 'å', AA: 'Å', i: 'ı', j: 'ȷ',
    S: '§', P: '¶', dag: '†', ddag: '‡', copyright: '©', textcopyright: '©', textregistered: '®', texttrademark: '™',
    pounds: '£', textsterling: '£', euro: '€', texteuro: '€', textdegree: '°', ldots: '…', dots: '…', textellipsis: '…',
    textendash: '–', textemdash: '—', textbullet: '•', textbackslash: '\\', textasciitilde: '~', textasciicircum: '^',
    textbar: '|', textless: '<', textgreater: '>', textunderscore: '_', textquoteleft: '‘', textquoteright: '’',
    textquotedblleft: '“', textquotedblright: '”', guillemotleft: '«', guillemotright: '»', checkmark: '✓',
    LaTeX: 'L<sup class="la">a</sup>T<sub class="te">e</sub>X', LaTeXe: 'L<sup class="la">a</sup>T<sub class="te">e</sub>X 2ε', TeX: 'T<sub class="te">e</sub>X',
    BibTeX: 'BibT<sub class="te">e</sub>X', XeTeX: 'XeT<sub class="te">e</sub>X', LuaTeX: 'LuaT<sub class="te">e</sub>X',
    quad: '\u2003', qquad: '\u2003\u2003', enspace: '\u2002', thinspace: '\u2009', textvisiblespace: '␣', slash: '/',
    today: new Date().toLocaleDateString(undefined, { year: 'numeric', month: 'long', day: 'numeric' })
  };
  const ESCAPES = { '&': '&amp;', '%': '%', '$': '$', '#': '#', '_': '_', '{': '{', '}': '}', ' ': ' ', ',': '\u2009', ';': '\u2005', ':': '\u2005', '!': '', '/': '', '-': '\u00AD', '@': '', '\\': '<br>', '|': '‖' };
  const IGNORE_NO_ARG = new Set(['noindent', 'indent', 'centering', 'raggedright', 'raggedleft', 'small', 'footnotesize', 'scriptsize', 'tiny', 'large', 'Large', 'LARGE', 'huge', 'Huge', 'normalsize', 'normalfont', 'rmfamily', 'sffamily', 'ttfamily', 'upshape', 'mdseries', 'newpage', 'clearpage', 'cleardoublepage', 'pagebreak', 'nopagebreak', 'smallskip', 'medskip', 'bigskip', 'hfill', 'vfill', 'protect', 'relax', 'appendix', 'frontmatter', 'mainmatter', 'backmatter', 'maketitle_', 'onecolumn', 'twocolumn', 'sloppy', 'fussy', 'selectfont', 'item_', 'nocite_', 'printindex', 'listoffigures', 'listoftables', 'hline', 'toprule', 'midrule', 'bottomrule', 'FloatBarrier', 'leavevmode', 'null', 'strut', 'xspace', 'unskip', 'ignorespaces', 'break', 'allowbreak', 'nobreak', 'makeatletter', 'makeatother']);
  const IGNORE_WITH_ARGS = { vspace: 1, hspace: 1, vskip: 0, hskip: 0, label: 1, pagestyle: 1, thispagestyle: 1, setlength: 2, addtolength: 2, setcounter: 2, addtocounter: 2, newlength: 1, linespread: 1, bibliographystyle: 1, usepackage: 1, RequirePackage: 1, documentclass: 1, geometry: 1, hypersetup: 1, graphicspath: 1, addbibresource: 1, fontsize: 2, color: 1, pagenumbering: 1, newcounter: 1, setstretch: 1, definecolor: 3, captionsetup: 1, lstset: 1, sisetup: 1, tikzset: 1, pgfplotsset: 1, newgeometry: 1, enlargethispage: 1, cline: 1, cmidrule: 1, addlinespace: 0, nocite: 1, index: 1, glsaddall: 0, phantom: 1, hphantom: 1, vphantom: 1, rule: 2, raisebox: 1, includeonly: 1, bibliography_: 1, newacronym: 3, newglossaryentry: 2, acrodef: 2, DeclareAcronym: 2, theoremstyle: 1, numberwithin: 2, input_: 1 };
  const SECTION_LEVELS = { part: 0, chapter: 1, section: 2, subsection: 3, subsubsection: 4, paragraph: 5, subparagraph: 6 };
  const MATH_ENVS = { equation: 'single', 'equation*': 'single', displaymath: 'single', math: 'inline', align: 'aligned', 'align*': 'aligned', flalign: 'aligned', 'flalign*': 'aligned', alignat: 'alignat', 'alignat*': 'alignat', gather: 'gathered', 'gather*': 'gathered', multline: 'gathered', 'multline*': 'gathered', eqnarray: 'eqnarray', 'eqnarray*': 'eqnarray', split: 'aligned' };
  const THEOREMS = { theorem: 'Theorem', lemma: 'Lemma', proposition: 'Proposition', corollary: 'Corollary', definition: 'Definition', remark: 'Remark', example: 'Example', conjecture: 'Conjecture', assumption: 'Assumption', hypothesis: 'Hypothesis', claim: 'Claim', note: 'Note', observation: 'Observation', problem: 'Problem', exercise: 'Exercise', notation: 'Notation', fact: 'Fact', axiom: 'Axiom', case: 'Case', question: 'Question', algorithm_: 'Algorithm' };
  const VERBATIM_ENVS = new Set(['verbatim', 'verbatim*', 'Verbatim', 'lstlisting', 'minted', 'comment', 'filecontents', 'filecontents*', 'alltt', 'BVerbatim', 'LVerbatim']);
  const CITE_COMMANDS = new Set(['cite', 'citep', 'citet', 'citealp', 'citealt', 'citeauthor', 'citeyear', 'citeyearpar', 'parencite', 'textcite', 'autocite', 'autocites', 'footcite', 'fullcite', 'Cite', 'Citep', 'Citet', 'Parencite', 'Textcite', 'Autocite', 'smartcite', 'supercite', 'nocite']);

  function escapeHTML(text) {
    return String(text).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  }

  function stripComments(src) {
    const lines = src.split('\n');
    for (let n = 0; n < lines.length; n++) {
      const line = lines[n];
      for (let i = 0; i < line.length; i++) {
        if (line[i] === '\\') { i++; continue; }
        if (line[i] === '%') { lines[n] = line.slice(0, i) + (line.slice(0, i).trim() === '' ? '\u0000C' : ''); break; }
      }
    }
    return lines.join('\n').replace(/\u0000C\n/g, '').replace(/\u0000C/g, '');
  }

  function readGroup(src, i, open, close) {
    let depth = 0;
    for (let j = i; j < src.length; j++) {
      const c = src[j];
      if (c === '\\') { j++; continue; }
      if (c === open) depth++;
      else if (c === close) { depth--; if (depth === 0) return { text: src.slice(i + 1, j), end: j + 1 }; }
    }
    return { text: src.slice(i + 1), end: src.length };
  }

  function skipSpace(src, i, allowNewlines) {
    while (i < src.length) {
      const c = src[i];
      if (c === ' ' || c === '\t' || (c === '\n' && allowNewlines && src[i + 1] !== '\n')) i++;
      else break;
    }
    return i;
  }

  function readArg(src, i) {
    const j = skipSpace(src, i, true);
    if (src[j] === '{') return readGroup(src, j, '{', '}');
    if (src[j] === '\\') {
      const m = /^\\([A-Za-z@]+|.)/.exec(src.slice(j));
      if (m) return { text: m[0], end: j + m[0].length };
    }
    if (j < src.length && src[j] !== '}') return { text: src[j], end: j + 1 };
    return { text: '', end: j };
  }

  function readOptArg(src, i) {
    const j = skipSpace(src, i, true);
    if (src[j] !== '[') return null;
    let depth = 0;
    for (let k = j + 1; k < src.length; k++) {
      const c = src[k];
      if (c === '\\') { k++; continue; }
      if (c === '{') depth++;
      else if (c === '}') depth--;
      else if (c === ']' && depth === 0) return { text: src.slice(j + 1, k), end: k + 1 };
    }
    return null;
  }

  function findEnvEnd(src, i, name) {
    const begin = '\\begin{' + name + '}';
    const end = '\\end{' + name + '}';
    let depth = 1;
    let k = i;
    while (k < src.length) {
      const nb = src.indexOf(begin, k);
      const ne = src.indexOf(end, k);
      if (ne < 0) return { body: src.slice(i), end: src.length };
      if (nb >= 0 && nb < ne) { depth++; k = nb + begin.length; continue; }
      depth--;
      if (depth === 0) return { body: src.slice(i, ne), end: ne + end.length };
      k = ne + end.length;
    }
    return { body: src.slice(i), end: src.length };
  }

  function splitTopLevel(src, separator) {
    const parts = [];
    let depth = 0;
    let envDepth = 0;
    let last = 0;
    for (let i = 0; i < src.length; i++) {
      const c = src[i];
      if (c === '\\') {
        if (src.startsWith('\\begin{', i)) envDepth++;
        else if (src.startsWith('\\end{', i)) envDepth--;
        else if (separator === '\\\\' && src[i + 1] === '\\' && depth === 0 && envDepth === 0) {
          parts.push(src.slice(last, i));
          i++;
          const opt = readOptArg(src, i + 1);
          if (opt) i = opt.end - 1;
          last = i + 1;
          continue;
        }
        i++;
        continue;
      }
      if (c === '{') depth++;
      else if (c === '}') depth--;
      else if (separator === '&' && c === '&' && depth === 0 && envDepth === 0) {
        parts.push(src.slice(last, i));
        last = i + 1;
      }
    }
    parts.push(src.slice(last));
    return parts;
  }

  function parseMacros(preamble) {
    const macros = {};
    const textMacros = {};
    const theorems = {};
    const re = /\\(?:re)?newcommand\*?\s*(?:\{\s*(\\[A-Za-z@]+)\s*\}|(\\[A-Za-z@]+))\s*(?:\[(\d)\])?\s*(?:\[([^\]]*)\])?\s*/g;
    let m;
    while ((m = re.exec(preamble))) {
      const name = m[1] || m[2];
      const arg = readArg(preamble, re.lastIndex);
      if (!arg.text && arg.end === re.lastIndex) continue;
      macros[name] = arg.text;
      textMacros[name.slice(1)] = { args: m[3] ? parseInt(m[3], 10) : 0, body: arg.text, optDefault: m[4] };
      re.lastIndex = arg.end;
    }
    const reDef = /\\def\s*(\\[A-Za-z@]+)\s*((?:#\d)*)\s*\{/g;
    while ((m = reDef.exec(preamble))) {
      const group = readGroup(preamble, reDef.lastIndex - 1, '{', '}');
      macros[m[1]] = group.text;
      textMacros[m[1].slice(1)] = { args: m[2] ? m[2].length / 2 : 0, body: group.text };
      reDef.lastIndex = group.end;
    }
    const reOp = /\\DeclareMathOperator(\*?)\s*\{?\s*(\\[A-Za-z]+)\s*\}?\s*\{([^}]*)\}/g;
    while ((m = reOp.exec(preamble))) {
      macros[m[2]] = m[1] ? '\\operatorname*{' + m[3] + '}' : '\\operatorname{' + m[3] + '}';
    }
    const reThm = /\\newtheorem\*?\s*\{([^}]+)\}\s*(?:\[[^\]]*\])?\s*\{([^}]+)\}/g;
    while ((m = reThm.exec(preamble))) theorems[m[1].trim()] = m[2].trim();
    return { macros, textMacros, theorems };
  }

  function extractMeta(preamble, all) {
    const meta = {};
    const one = (name, src) => {
      const re = new RegExp('\\\\' + name + '\\s*(?:\\[[^\\]]*\\])?\\s*\\{');
      const m = re.exec(src);
      if (!m) return null;
      return readGroup(src, m.index + m[0].length - 1, '{', '}').text;
    };
    const cls = /\\documentclass\s*(?:\[([^\]]*)\])?\s*\{([^}]+)\}/.exec(preamble);
    if (cls) { meta.documentClass = cls[2].trim(); meta.classOptions = cls[1] ? cls[1].split(',').map(s => s.trim()).filter(Boolean) : []; }
    meta.packages = [];
    const pk = /\\(?:usepackage|RequirePackage)\s*(?:\[[^\]]*\])?\s*\{([^}]+)\}/g;
    let m;
    while ((m = pk.exec(preamble))) m[1].split(',').map(s => s.trim()).filter(Boolean).forEach(p => meta.packages.push(p));
    meta.title = one('title', all);
    meta.author = one('author', all);
    meta.date = one('date', all);
    return meta;
  }

  function Renderer(options) {
    this.macros = options.macros || {};
    this.textMacros = options.textMacros || {};
    this.theoremNames = Object.assign({}, THEOREMS, options.theorems || {});
    this.meta = options.meta || {};
    this.counters = [0, 0, 0, 0, 0, 0, 0];
    this.useChapters = !!options.useChapters;
    this.labels = {};
    this.lastNumber = '';
    this.footnotes = [];
    this.headings = [];
    this.citations = [];
    this.equationCount = 0;
    this.figureCount = 0;
    this.tableCount = 0;
    this.theoremCounts = {};
    this.stats = { equations: 0, figures: 0, tables: 0, citations: 0, footnotes: 0, images: 0, inputs: [] };
    this.envStack = [];
    this.expansionDepth = 0;
    this.depth = 0;
    this.inTitle = false;
  }

  Renderer.prototype.math = function (tex, display) {
    const cleaned = tex.replace(/\\label\s*\{[^}]*\}/g, '').replace(/\\(?:nonumber|notag)\b/g, '');
    if (root.katex) {
      try {
        return root.katex.renderToString(cleaned, { displayMode: display, throwOnError: false, strict: 'ignore', trust: false, macros: Object.assign({}, this.macros) });
      } catch (e) {}
    }
    return '<code class="tex">' + escapeHTML(cleaned) + '</code>';
  };

  Renderer.prototype.recordLabels = function (src, number) {
    const re = /\\label\s*\{([^}]*)\}/g;
    let m;
    while ((m = re.exec(src))) this.labels[m[1].trim()] = number;
  };

  Renderer.prototype.heading = function (name, star, short, title) {
    const level = SECTION_LEVELS[name];
    let number = '';
    if (!star && level <= 4 && !(name === 'part')) {
      this.counters[level]++;
      for (let k = level + 1; k < this.counters.length; k++) this.counters[k] = 0;
      const startLevel = this.useChapters ? 1 : 2;
      if (level >= startLevel) number = this.counters.slice(startLevel, level + 1).join('.');
      else if (level === 1) number = String(this.counters[1]);
      this.lastNumber = number;
    }
    const html = this.inline(title);
    const id = 'sec-' + this.headings.length;
    this.headings.push({ level, number, html, id });
    const tag = 'h' + Math.min(6, Math.max(1, level + (this.useChapters ? 1 : 0)));
    return '\u0000P\u0000<' + tag + ' id="' + id + '" class="lvl' + level + '">' + (number ? '<span class="num">' + number + '</span>' : '') + html + '</' + tag + '>\u0000P\u0000';
  };

  Renderer.prototype.inline = function (src) {
    return this.convert(src).replace(/\u0000P\u0000/g, ' ').replace(/\u0000ITEM(?:\[[^\u0000]*\])?\u0000/g, '');
  };

  Renderer.prototype.expandMacro = function (name, src, i) {
    const def = this.textMacros[name];
    let body = def.body;
    let end = i;
    let start = 1;
    if (def.optDefault !== undefined) {
      const opt = readOptArg(src, end);
      body = body.split('#1').join(opt ? opt.text : def.optDefault);
      if (opt) end = opt.end;
      start = 2;
    }
    for (let n = start; n <= def.args; n++) {
      const arg = readArg(src, end);
      body = body.split('#' + n).join(arg.text);
      end = arg.end;
    }
    if (this.expansionDepth > 20) return { html: '', end };
    this.expansionDepth++;
    const html = this.convert(body);
    this.expansionDepth--;
    return { html, end };
  };

  Renderer.prototype.convert = function (src) {
    if (this.depth > 150) return escapeHTML(src);
    this.depth++;
    try { return this.convertInner(src); } finally { this.depth--; }
  };

  Renderer.prototype.convertInner = function (src) {
    let out = '';
    let i = 0;
    const n = src.length;
    while (i < n) {
      const c = src[i];
      if (c === '\\') {
        const res = this.command(src, i);
        out += res.html;
        i = res.end;
        continue;
      }
      if (c === '$') {
        if (src[i + 1] === '$') {
          const close = src.indexOf('$$', i + 2);
          const end = close < 0 ? n : close;
          out += '\u0000P\u0000<div class="display-math">' + this.math(src.slice(i + 2, end), true) + '</div>\u0000P\u0000';
          this.stats.equations++;
          i = end + 2;
        } else {
          let j = i + 1;
          while (j < n && src[j] !== '$') { if (src[j] === '\\') j++; j++; }
          out += this.math(src.slice(i + 1, j), false);
          i = j + 1;
        }
        continue;
      }
      if (c === '{') {
        const group = readGroup(src, i, '{', '}');
        out += this.convert(group.text);
        i = group.end;
        continue;
      }
      if (c === '}') { i++; continue; }
      if (c === '~') { out += '&nbsp;'; i++; continue; }
      if (c === '&') { out += ' '; i++; continue; }
      if (c === '\n') {
        let j = i;
        let count = 0;
        while (j < n && (src[j] === '\n' || src[j] === ' ' || src[j] === '\t')) { if (src[j] === '\n') count++; j++; }
        out += count >= 2 ? '\u0000P\u0000' : ' ';
        i = j;
        continue;
      }
      if (c === '`' && src[i + 1] === '`') { out += '“'; i += 2; continue; }
      if (c === "'" && src[i + 1] === "'") { out += '”'; i += 2; continue; }
      if (c === '`') { out += '‘'; i++; continue; }
      if (c === "'") { out += '’'; i++; continue; }
      if (c === '-' && src[i + 1] === '-') {
        if (src[i + 2] === '-') { out += '—'; i += 3; } else { out += '–'; i += 2; }
        continue;
      }
      if (c === '<') { out += '&lt;'; i++; continue; }
      if (c === '>') { out += '&gt;'; i++; continue; }
      if (c === '"') { out += '&quot;'; i++; continue; }
      if (c === '#' || c === '^' || c === '_') { out += escapeHTML(c); i++; continue; }
      let j = i + 1;
      while (j < n && !'\\$%{}~&\n`\'-<>"#^_'.includes(src[j])) j++;
      out += src.slice(i, j);
      i = j;
    }
    return out;
  };

  Renderer.prototype.command = function (src, i) {
    const m = /^\\([A-Za-z@]+\*?|.)/.exec(src.slice(i, i + 64));
    if (!m) return { html: '\\', end: i + 1 };
    let name = m[1];
    const end = i + m[0].length;
    let star = false;
    if (name.length > 1 && name.endsWith('*')) { star = true; name = name.slice(0, -1); }
    const isWord = /^[A-Za-z@]/.test(name);
    const swallow = (e) => { if (!isWord) return e; while (src[e] === ' ' || src[e] === '\t') e++; return e; };

    if (name in ACCENTS && (!isWord || /^[\{A-Za-z\\]/.test(src[end] || ''))) {
      const arg = isWord ? readArg(src, end) : (src[end] === '{' ? readGroup(src, end, '{', '}') : { text: src[end] || '', end: end + 1 });
      let base = arg.text.replace(/^\\([ij])$/, (_, x) => (x === 'i' ? 'i' : 'j'));
      const converted = this.inline(base);
      return { html: (converted.charAt(0) + ACCENTS[name]).normalize('NFC') + converted.slice(1), end: arg.end };
    }
    if (!isWord) {
      if (name === '(') { const close = src.indexOf('\\)', end); const e = close < 0 ? src.length : close; return { html: this.math(src.slice(end, e), false), end: e + 2 }; }
      if (name === '[') { const close = src.indexOf('\\]', end); const e = close < 0 ? src.length : close; this.stats.equations++; return { html: '\u0000P\u0000<div class="display-math">' + this.math(src.slice(end, e), true) + '</div>\u0000P\u0000', end: e + 2 }; }
      if (name === '\\') { const opt = readOptArg(src, end); let e = opt ? opt.end : end; if (src[e] === '*') e++; return { html: '<br>', end: e }; }
      if (name in ESCAPES) return { html: ESCAPES[name], end };
      return { html: escapeHTML(name), end };
    }

    if (name in this.textMacros && this.expansionDepth < 20) {
      const r = this.expandMacro(name, src, end);
      return r;
    }
    if (name in SYMBOLS) return { html: SYMBOLS[name], end: swallow(end) };
    if (IGNORE_NO_ARG.has(name)) return { html: '', end: swallow(end) };
    if (name in IGNORE_WITH_ARGS) {
      let e = end;
      const opt = readOptArg(src, e); if (opt) e = opt.end;
      for (let k = 0; k < IGNORE_WITH_ARGS[name]; k++) e = readArg(src, e).end;
      if (name === 'label') {
        const label = src.slice(end, e).replace(/^\s*\{|\}\s*$/g, '').trim();
        this.labels[label] = this.lastNumber;
      }
      return { html: '', end: e };
    }
    if (name in SECTION_LEVELS) {
      const base = name;
      let e = end;
      const opt = readOptArg(src, e); if (opt) e = opt.end;
      const arg = readArg(src, e);
      return { html: this.heading(base, star, opt && opt.text, arg.text), end: arg.end };
    }

    switch (name) {
      case 'begin': {
        const envArg = readArg(src, end);
        return this.environment(envArg.text.trim(), src, envArg.end);
      }
      case 'end': return { html: '', end: readArg(src, end).end };
      case 'par': return { html: '\u0000P\u0000', end: swallow(end) };
      case 'newline': case 'linebreak': case 'cr': return { html: '<br>', end: swallow(end) };
      case 'item': {
        const opt = readOptArg(src, end);
        return { html: '\u0000ITEM' + (opt ? '[' + this.inline(opt.text) + ']' : '') + '\u0000', end: opt ? opt.end : swallow(end) };
      }
      case 'textbf': case 'mathbf': case 'bm': case 'boldsymbol': { const a = readArg(src, end); return { html: '<strong>' + this.inline(a.text) + '</strong>', end: a.end }; }
      case 'textit': case 'emph': case 'textsl': case 'mathit': { const a = readArg(src, end); return { html: '<em>' + this.inline(a.text) + '</em>', end: a.end }; }
      case 'texttt': case 'code': case 'path': case 'lstinline': case 'verb': {
        if (name === 'verb' || name === 'lstinline') {
          let e = end;
          if (src[e] === '[') { const o = readOptArg(src, e); if (o) e = o.end; }
          const delim = src[e];
          if (delim === '{') { const g = readGroup(src, e, '{', '}'); return { html: '<code>' + escapeHTML(g.text) + '</code>', end: g.end }; }
          const close = src.indexOf(delim, e + 1);
          const stop = close < 0 ? src.length : close;
          return { html: '<code>' + escapeHTML(src.slice(e + 1, stop)) + '</code>', end: stop + 1 };
        }
        const a = readArg(src, end); return { html: '<code>' + this.inline(a.text) + '</code>', end: a.end };
      }
      case 'underline': case 'uline': { const a = readArg(src, end); return { html: '<u>' + this.inline(a.text) + '</u>', end: a.end }; }
      case 'sout': case 'st': { const a = readArg(src, end); return { html: '<s>' + this.inline(a.text) + '</s>', end: a.end }; }
      case 'textsc': { const a = readArg(src, end); return { html: '<span class="sc">' + this.inline(a.text) + '</span>', end: a.end }; }
      case 'textsuperscript': { const a = readArg(src, end); return { html: '<sup>' + this.inline(a.text) + '</sup>', end: a.end }; }
      case 'textsubscript': { const a = readArg(src, end); return { html: '<sub>' + this.inline(a.text) + '</sub>', end: a.end }; }
      case 'textrm': case 'textsf': case 'textup': case 'textmd': case 'textnormal': case 'mbox': case 'hbox': case 'text': case 'makebox': case 'fbox': case 'framebox': case 'enquote_': {
        let e = end; let o; while ((o = readOptArg(src, e))) e = o.end;
        const a = readArg(src, e); return { html: (name === 'fbox' || name === 'framebox' ? '<span class="boxed">' : '<span>') + this.inline(a.text) + '</span>', end: a.end };
      }
      case 'enquote': { const a = readArg(src, end); return { html: '“' + this.inline(a.text) + '”', end: a.end }; }
      case 'textcolor': case 'colorbox': { const c1 = readArg(src, end); const a = readArg(src, c1.end); return { html: '<span>' + this.inline(a.text) + '</span>', end: a.end }; }
      case 'footnote': case 'thanks': case 'footnotetext': {
        let e = end; const o = readOptArg(src, e); if (o) e = o.end;
        const a = readArg(src, e);
        this.footnotes.push(this.inline(a.text));
        this.stats.footnotes++;
        const k = this.footnotes.length;
        return { html: '<sup class="fn"><a href="#fn' + k + '">' + k + '</a></sup>', end: a.end };
      }
      case 'url': { const a = readArg(src, end); const u = a.text.trim(); return { html: '<a href="' + escapeHTML(u) + '">' + escapeHTML(u) + '</a>', end: a.end }; }
      case 'href': { const u = readArg(src, end); const t = readArg(src, u.end); return { html: '<a href="' + escapeHTML(u.text.trim()) + '">' + this.inline(t.text) + '</a>', end: t.end }; }
      case 'ref': case 'cref': case 'Cref': case 'autoref': case 'pageref': case 'eqref': case 'nameref': case 'vref': {
        const a = readArg(src, end);
        const keys = a.text.split(',').map(s => s.trim()).filter(Boolean);
        const prefix = { cref: '', Cref: '', autoref: '' }[name] || '';
        const html = keys.map(k => '<span class="ref" data-ref="' + escapeHTML(k) + '" data-kind="' + name + '">' + prefix + '</span>').join(', ');
        return { html, end: a.end };
      }
      default: break;
    }

    if (CITE_COMMANDS.has(name)) {
      let e = end;
      const notes = [];
      let o;
      while ((o = readOptArg(src, e))) { notes.push(o.text); e = o.end; }
      const a = readArg(src, e);
      const keys = a.text.split(',').map(s => s.trim()).filter(Boolean);
      keys.forEach(k => { if (!this.citations.includes(k)) this.citations.push(k); });
      this.stats.citations += keys.length;
      if (name === 'nocite') return { html: '', end: a.end };
      const note = notes.length ? notes[notes.length - 1] : '';
      const body = keys.map(k => '<span class="cite-key">' + escapeHTML(k) + '</span>').join('; ') + (note ? ', ' + this.inline(note) : '');
      const textual = /^(citet|Citet|textcite|Textcite|citeauthor|citealt)$/.test(name);
      return { html: textual ? '<span class="cite">' + body + '</span>' : '<span class="cite">[' + body + ']</span>', end: a.end };
    }

    switch (name) {
      case 'maketitle': return { html: '\u0000P\u0000' + this.titleBlock() + '\u0000P\u0000', end: swallow(end) };
      case 'tableofcontents': return { html: '\u0000P\u0000<nav class="toc" data-toc="1"></nav>\u0000P\u0000', end: swallow(end) };
      case 'title': case 'author': case 'date': case 'subtitle': case 'affiliation': case 'institute': case 'email': case 'keywords': case 'address': {
        let e = end; const o = readOptArg(src, e); if (o) e = o.end;
        const a = readArg(src, e);
        if (name === 'keywords') return { html: '\u0000P\u0000<p class="keywords"><strong>Keywords:</strong> ' + this.inline(a.text) + '</p>\u0000P\u0000', end: a.end };
        return { html: '', end: a.end };
      }
      case 'caption': case 'subcaption': case 'captionof': {
        let e = end;
        if (name === 'captionof') e = readArg(src, e).end;
        const o = readOptArg(src, e); if (o) e = o.end;
        const a = readArg(src, e);
        const env = this.envStack[this.envStack.length - 1] || '';
        let label;
        if (/^table/.test(env)) { this.tableCount++; label = 'Table ' + this.tableCount; this.lastNumber = String(this.tableCount); }
        else { this.figureCount++; label = 'Figure ' + this.figureCount; this.lastNumber = String(this.figureCount); }
        return { html: '<figcaption><strong>' + label + ':</strong> ' + this.inline(a.text) + '</figcaption>', end: a.end };
      }
      case 'includegraphics': case 'includesvg': case 'includepdf': {
        let e = end; const o = readOptArg(src, e); if (o) e = o.end;
        const a = readArg(src, e);
        this.stats.images++;
        return { html: '<div class="image-placeholder"><span>Image</span> ' + escapeHTML(a.text.trim()) + '</div>', end: a.end };
      }
      case 'input': case 'include': case 'subfile': case 'import': case 'subimport': {
        let e = end;
        if (name === 'import' || name === 'subimport') e = readArg(src, e).end;
        const a = readArg(src, e);
        this.stats.inputs.push(a.text.trim());
        return { html: '\u0000P\u0000<div class="included">Included file: <code>' + escapeHTML(a.text.trim()) + '</code></div>\u0000P\u0000', end: a.end };
      }
      case 'bibliography': case 'printbibliography': {
        let e = end;
        if (name === 'bibliography') e = readArg(src, e).end; else { const o = readOptArg(src, e); if (o) e = o.end; }
        return { html: '\u0000P\u0000<section class="references" data-refs="1"></section>\u0000P\u0000', end: e };
      }
      case 'newcommand': case 'renewcommand': case 'providecommand': case 'DeclareMathOperator': case 'newtheorem': case 'def': case 'let': case 'newenvironment': case 'renewenvironment': case 'DeclareRobustCommand': {
        let e = end;
        if (name === 'def') { const mm = /^\s*\\[A-Za-z@]+[^{]*/.exec(src.slice(e)); if (mm) e += mm[0].length; return { html: '', end: readArg(src, e).end }; }
        if (name === 'let') { const mm = /^\s*\\[A-Za-z@]+\s*=?\s*\\[A-Za-z@]+/.exec(src.slice(e)); return { html: '', end: e + (mm ? mm[0].length : 0) }; }
        if (src[e] === '*') e++;
        e = readArg(src, e).end;
        let o; while ((o = readOptArg(src, e))) e = o.end;
        e = readArg(src, e).end;
        if (name === 'newenvironment' || name === 'renewenvironment') e = readArg(src, e).end;
        if (name === 'newtheorem') { const o2 = readOptArg(src, e); if (o2) e = o2.end; }
        return { html: '', end: e };
      }
      case 'bibitem': {
        let e = end; const o = readOptArg(src, e); if (o) e = o.end;
        const a = readArg(src, e);
        return { html: '\u0000ITEM[' + escapeHTML(o ? o.text : a.text.trim()) + ']\u0000', end: a.end };
      }
      case 'and': return { html: '\u0000AND\u0000', end: swallow(end) };
      case 'multicolumn': {
        const count = readArg(src, end); const spec = readArg(src, count.end); const a = readArg(src, spec.end);
        return { html: '\u0000COLSPAN' + (parseInt(count.text, 10) || 1) + '\u0000' + this.inline(a.text), end: a.end };
      }
      case 'multirow': {
        const rows = readArg(src, end); let e = rows.end; const o = readOptArg(src, e); if (o) e = o.end;
        const width = readArg(src, e); const a = readArg(src, width.end);
        return { html: this.inline(a.text), end: a.end };
      }
      default: break;
    }

    let e = end;
    let o;
    while ((o = readOptArg(src, e))) e = o.end;
    const j = skipSpace(src, e, false);
    if (src[j] === '{') {
      const a = readGroup(src, j, '{', '}');
      return { html: this.inline(a.text), end: a.end };
    }
    return { html: '', end: swallow(e) };
  };

  Renderer.prototype.titleBlock = function () {
    if (this.inTitle) return '';
    this.inTitle = true;
    try { return this.titleBlockInner(); } finally { this.inTitle = false; }
  };

  Renderer.prototype.titleBlockInner = function () {
    const meta = this.meta;
    let html = '<header class="title-block">';
    if (meta.title) html += '<h1 class="doc-title">' + this.inline(meta.title) + '</h1>';
    if (meta.author) {
      const authors = this.inline(meta.author).split('\u0000AND\u0000').map(s => s.trim()).filter(Boolean);
      html += '<div class="authors">' + authors.map(a => '<span class="author">' + a + '</span>').join('') + '</div>';
    }
    const date = meta.date === null || meta.date === undefined ? SYMBOLS.today : this.inline(meta.date);
    if (date) html += '<div class="date">' + date + '</div>';
    return html + '</header>';
  };

  Renderer.prototype.list = function (tag, body, cls) {
    const html = this.convert(body);
    const parts = html.split(/\u0000ITEM((?:\[[^\u0000]*\])?)\u0000/);
    let out = '<' + tag + (cls ? ' class="' + cls + '"' : '') + '>';
    for (let k = 1; k < parts.length; k += 2) {
      const label = parts[k] ? parts[k].slice(1, -1) : '';
      const content = paragraphs(parts[k + 1] || '', true);
      if (tag === 'dl') out += '<dt>' + label + '</dt><dd>' + content + '</dd>';
      else if (label) out += '<li class="labeled"><span class="item-label">' + label + '</span> ' + content + '</li>';
      else out += '<li>' + content + '</li>';
    }
    return out + '</' + tag + '>';
  };

  Renderer.prototype.table = function (body) {
    const rows = splitTopLevel(body.replace(/\\(?:hline|toprule|midrule|bottomrule|endhead|endfirsthead|endfoot|endlastfoot)\b/g, '').replace(/\\(?:cline|cmidrule)(?:\([^)]*\))?\s*\{[^}]*\}/g, ''), '\\\\')
      .map(r => r.trim()).filter(r => r.length > 0);
    let out = '<table class="tabular">';
    rows.forEach(row => {
      out += '<tr>';
      splitTopLevel(row, '&').forEach(cell => {
        let html = this.inline(cell.trim());
        const span = /^\u0000COLSPAN(\d+)\u0000/.exec(html);
        let attrs = '';
        if (span) { attrs = ' colspan="' + span[1] + '"'; html = html.slice(span[0].length); }
        out += '<td' + attrs + '>' + html.replace(/\u0000COLSPAN\d+\u0000/g, '') + '</td>';
      });
      out += '</tr>';
    });
    return out + '</table>';
  };

  Renderer.prototype.environment = function (name, src, start) {
    const base = name.replace(/\*$/, '');
    let e = start;
    if (VERBATIM_ENVS.has(name)) {
      let language = '';
      if (name === 'minted') { const o = readOptArg(src, e); if (o) e = o.end; const l = readArg(src, e); language = l.text.trim(); e = l.end; }
      if (name === 'lstlisting') { const o = readOptArg(src, e); if (o) { e = o.end; const lm = /language\s*=\s*\{?([A-Za-z+#]+)/i.exec(o.text); if (lm) language = lm[1].toLowerCase(); } }
      const env = findEnvEnd(src, e, name);
      if (name === 'comment' || name.startsWith('filecontents')) return { html: '', end: env.end };
      const code = env.body.replace(/^\n/, '').replace(/\s+$/, '');
      return { html: '\u0000P\u0000<pre class="listing"><code' + (language ? ' class="language-' + escapeHTML(language) + '"' : ' class="nohighlight"') + '>' + escapeHTML(code) + '</code></pre>\u0000P\u0000', end: env.end };
    }

    if (name in MATH_ENVS) {
      const kind = MATH_ENVS[name];
      if (name === 'alignat' || name === 'alignat*') e = readArg(src, e).end;
      const env = findEnvEnd(src, e, name);
      const body = env.body.trim();
      this.stats.equations++;
      if (kind === 'inline') return { html: this.math(body, false), end: env.end };
      let tex = body;
      if (kind === 'aligned') tex = '\\begin{aligned}' + body + '\\end{aligned}';
      else if (kind === 'alignat') tex = '\\begin{aligned}' + body + '\\end{aligned}';
      else if (kind === 'gathered') tex = /\\\\/.test(body) ? '\\begin{gathered}' + body + '\\end{gathered}' : body;
      else if (kind === 'eqnarray') tex = '\\begin{array}{rcl}' + body + '\\end{array}';
      let number = '';
      if (!name.endsWith('*') && name !== 'displaymath' && !/^\s*\\(?:nonumber|notag)\b/.test(body) && !/\\(?:nonumber|notag)\s*$/.test(body)) {
        this.equationCount++;
        number = String(this.equationCount);
        this.recordLabels(body, number);
      }
      const tag = number ? '<span class="eqno">(' + number + ')</span>' : '';
      return { html: '\u0000P\u0000<div class="display-math numbered">' + this.math(tex, true) + tag + '</div>\u0000P\u0000', end: env.end };
    }

    const env = findEnvEnd(src, e, name);
    let body = env.body;
    this.envStack.push(name);
    let html;
    try {
      switch (base) {
        case 'document': html = this.convert(body); break;
        case 'abstract': html = '\u0000P\u0000<section class="abstract"><h4>Abstract</h4>' + paragraphs(this.convert(body)) + '</section>\u0000P\u0000'; break;
        case 'itemize': case 'compactitem': case 'inlinelist': { const o = readOptArg(body, 0); if (o && /^\s*\[/.test(body)) body = body.slice(o.end); html = '\u0000P\u0000' + this.list('ul', body) + '\u0000P\u0000'; break; }
        case 'enumerate': case 'compactenum': { const o = readOptArg(body, 0); if (o && /^\s*\[/.test(body)) body = body.slice(o.end); html = '\u0000P\u0000' + this.list('ol', body) + '\u0000P\u0000'; break; }
        case 'description': case 'compactdesc': html = '\u0000P\u0000' + this.list('dl', body) + '\u0000P\u0000'; break;
        case 'thebibliography': { const a = readArg(body, 0); body = body.slice(a.end); html = '\u0000P\u0000<section class="references"><h2>References</h2>' + this.list('ol', body, 'bibliography') + '</section>\u0000P\u0000'; break; }
        case 'quote': case 'quotation': case 'verse': html = '\u0000P\u0000<blockquote>' + paragraphs(this.convert(body)) + '</blockquote>\u0000P\u0000'; break;
        case 'center': case 'flushleft': case 'flushright': html = '\u0000P\u0000<div class="' + base + '">' + paragraphs(this.convert(body)) + '</div>\u0000P\u0000'; break;
        case 'figure': case 'wrapfigure': case 'table': case 'wraptable': case 'sidewaysfigure': case 'sidewaystable': case 'subfigure': case 'subtable': case 'minipage': {
          let b = body;
          const o = readOptArg(b, 0); if (o && /^\s*\[/.test(b)) b = b.slice(o.end);
          if (base === 'wrapfigure' || base === 'wraptable' || base === 'subfigure' || base === 'subtable' || base === 'minipage') { const w = readArg(b, 0); if (/^\s*\{/.test(b)) b = b.slice(w.end); }
          if (/^table|^figure/.test(base) && base.indexOf('sub') !== 0) { if (/^table/.test(base) || /^sidewaystable/.test(base)) this.stats.tables++; else this.stats.figures++; }
          html = '\u0000P\u0000<figure class="' + base + '">' + this.convert(b).replace(/\u0000P\u0000/g, ' ') + '</figure>\u0000P\u0000';
          break;
        }
        case 'tabular': case 'tabularx': case 'tabulary': case 'longtable': case 'tabu': case 'supertabular': case 'tblr': {
          let b = body;
          if (base === 'tabularx' || base === 'tabulary') { const w = readArg(b, 0); b = b.slice(w.end); }
          const o = readOptArg(b, 0); if (o && /^\s*\[/.test(b)) b = b.slice(o.end);
          const spec = readArg(b, 0); b = b.slice(spec.end);
          html = '\u0000P\u0000' + this.table(b) + '\u0000P\u0000';
          break;
        }
        case 'proof': {
          const o = readOptArg(body, 0); if (o && /^\s*\[/.test(body)) body = body.slice(o.end);
          html = '\u0000P\u0000<div class="proof"><em>' + (o ? this.inline(o.text) : 'Proof') + '.</em> ' + paragraphs(this.convert(body), true) + '<span class="qed">∎</span></div>\u0000P\u0000';
          break;
        }
        case 'frame': {
          const o = readOptArg(body, 0); if (o && /^\s*\[/.test(body)) body = body.slice(o.end);
          let title = '';
          if (/^\s*\{/.test(body)) { const t = readArg(body, 0); title = this.inline(t.text); body = body.slice(t.end); }
          const ft = /\\frametitle\s*\{/.exec(body);
          if (ft) { const g = readGroup(body, ft.index + ft[0].length - 1, '{', '}'); title = this.inline(g.text); body = body.slice(0, ft.index) + body.slice(g.end); }
          html = '\u0000P\u0000<section class="frame">' + (title ? '<h3>' + title + '</h3>' : '') + paragraphs(this.convert(body)) + '</section>\u0000P\u0000';
          break;
        }
        case 'tikzpicture': case 'pgfpicture': case 'picture': case 'forest': case 'circuitikz': case 'axis':
          this.stats.images++;
          html = '<div class="image-placeholder"><span>Diagram</span> ' + base + '</div>';
          break;
        default: {
          const theorem = this.theoremNames[base] || this.theoremNames[name];
          if (theorem) {
            const o = readOptArg(body, 0); if (o && /^\s*\[/.test(body)) body = body.slice(o.end);
            let number = '';
            if (!name.endsWith('*')) { this.theoremCounts[theorem] = (this.theoremCounts[theorem] || 0) + 1; number = ' ' + this.theoremCounts[theorem]; this.lastNumber = number.trim(); }
            html = '\u0000P\u0000<div class="theorem"><strong>' + escapeHTML(theorem) + number + '</strong>' + (o ? ' (' + this.inline(o.text) + ')' : '') + '<strong>.</strong> ' + paragraphs(this.convert(body), true) + '</div>\u0000P\u0000';
          } else {
            html = this.convert(body);
          }
        }
      }
    } finally {
      this.envStack.pop();
    }
    return { html, end: env.end };
  };

  const BLOCK = /^<(h\d|ul|ol|dl|div|table|pre|blockquote|figure|section|header|nav|hr|p)\b/;

  function paragraphs(html, inlineFirst) {
    const chunks = html.split('\u0000P\u0000').map(s => s.trim()).filter(Boolean);
    if (inlineFirst && chunks.length === 1 && !BLOCK.test(chunks[0])) return chunks[0];
    return chunks.map(chunk => (BLOCK.test(chunk) ? chunk : '<p>' + chunk + '</p>')).join('\n');
  }

  function protectVerbatim(src) {
    const saved = [];
    const names = Array.from(VERBATIM_ENVS).map(n => n.replace('*', '\\*')).join('|');
    const re = new RegExp('\\\\begin\\{(' + names + ')\\}([\\s\\S]*?)\\\\end\\{\\1\\}', 'g');
    const out = src.replace(re, (all) => { saved.push(all); return '\u0000V' + (saved.length - 1) + '\u0000'; })
      .replace(/\\verb\*?([^A-Za-z\s])([\s\S]*?)\1/g, (all) => { saved.push(all); return '\u0000V' + (saved.length - 1) + '\u0000'; });
    return { text: out, restore: s => s.replace(/\u0000V(\d+)\u0000/g, (_, k) => saved[parseInt(k, 10)]) };
  }

  function render(source) {
    const normalized = source.replace(/\r\n?/g, '\n');
    const protectedSource = protectVerbatim(normalized);
    const cleaned = protectedSource.restore(stripComments(protectedSource.text));
    const beginDoc = cleaned.indexOf('\\begin{document}');
    const preamble = beginDoc >= 0 ? cleaned.slice(0, beginDoc) : cleaned.split('\n').filter(l => /^\s*\\(documentclass|usepackage|newcommand|renewcommand|DeclareMathOperator|def|newtheorem)/.test(l)).join('\n');
    let body;
    if (beginDoc >= 0) {
      const env = findEnvEnd(cleaned, beginDoc + '\\begin{document}'.length, 'document');
      body = env.body;
    } else {
      body = cleaned;
    }
    const macroInfo = parseMacros(preamble + '\n' + (beginDoc >= 0 ? '' : ''));
    const meta = extractMeta(preamble, cleaned);
    const useChapters = /^(book|report|memoir|scrbook|scrreprt|thesis|phdthesis)/.test(meta.documentClass || '') || /\\chapter\b/.test(body);
    const r = new Renderer({ macros: macroInfo.macros, textMacros: macroInfo.textMacros, theorems: macroInfo.theorems, meta, useChapters });
    let html = paragraphs(r.convert(body));
    html = html.replace(/\u0000(?:AND|ITEM[^\u0000]*|COLSPAN\d+)\u0000/g, ' ');
    html = html.replace(/<span class="ref" data-ref="([^"]*)" data-kind="([^"]*)">([^<]*)<\/span>/g, (all, key, kind, prefix) => {
      const value = r.labels[key.replace(/&quot;/g, '"')];
      const shown = value === undefined || value === '' ? '??' : value;
      return '<span class="ref' + (value === undefined ? ' missing' : '') + '" title="' + key + '">' + prefix + (kind === 'eqref' ? '(' + shown + ')' : shown) + '</span>';
    });
    if (r.headings.length) {
      const toc = '<h2 class="toc-title">Contents</h2><ul>' + r.headings.filter(h => h.level <= 3).map(h => '<li class="toc-l' + h.level + '"><a href="#' + h.id + '">' + (h.number ? '<span class="num">' + h.number + '</span>' : '') + h.html.replace(/<sup class="fn">.*?<\/sup>/g, '') + '</a></li>').join('') + '</ul>';
      html = html.replace('<nav class="toc" data-toc="1"></nav>', '<nav class="toc">' + toc + '</nav>');
    } else {
      html = html.replace('<nav class="toc" data-toc="1"></nav>', '');
    }
    const refList = r.citations.length ? '<h2>References</h2><p class="muted">Bibliography entries are generated when the document is compiled. Cited keys:</p><ol class="cited-keys">' + r.citations.map(k => '<li><code>' + escapeHTML(k) + '</code></li>').join('') + '</ol>' : '<h2>References</h2>';
    html = html.replace('<section class="references" data-refs="1"></section>', '<section class="references">' + refList + '</section>');
    if (r.footnotes.length) {
      html += '<section class="footnotes"><hr><ol>' + r.footnotes.map((f, k) => '<li id="fn' + (k + 1) + '">' + f + '</li>').join('') + '</ol></section>';
    }
    const plain = body.replace(/\\begin\{(equation|align|gather|multline|eqnarray|displaymath|verbatim|lstlisting|minted|tikzpicture)\*?\}[\s\S]*?\\end\{\1\*?\}/g, ' ')
      .replace(/\$\$[\s\S]*?\$\$|\$[^$]*\$|\\\[[\s\S]*?\\\]|\\\([\s\S]*?\\\)/g, ' x ')
      .replace(/\\[A-Za-z@]+\*?(\[[^\]]*\])?/g, ' ').replace(/[{}\\%&~^_#$]/g, ' ');
    const words = (plain.match(/[A-Za-zÀ-ÿ0-9][A-Za-zÀ-ÿ0-9'’-]*/g) || []).length;
    return {
      html,
      meta,
      stats: Object.assign({}, r.stats, { words, sections: r.headings.length, citedKeys: r.citations.length, labels: Object.keys(r.labels).length }),
      headings: r.headings
    };
  }

  function parseBib(source) {
    const entries = [];
    const strings = { jan: 'January', feb: 'February', mar: 'March', apr: 'April', may: 'May', jun: 'June', jul: 'July', aug: 'August', sep: 'September', oct: 'October', nov: 'November', dec: 'December' };
    const src = source.replace(/\r\n?/g, '\n');
    let i = 0;
    const n = src.length;
    const skipWS = () => { while (i < n && /\s/.test(src[i])) i++; };
    const readValue = () => {
      let parts = [];
      for (;;) {
        skipWS();
        if (src[i] === '{') { const g = readGroup(src, i, '{', '}'); parts.push(g.text); i = g.end; }
        else if (src[i] === '"') {
          let j = i + 1; let depth = 0;
          while (j < n) { const c = src[j]; if (c === '\\') { j += 2; continue; } if (c === '{') depth++; else if (c === '}') depth--; else if (c === '"' && depth === 0) break; j++; }
          parts.push(src.slice(i + 1, j)); i = j + 1;
        } else {
          const m = /^[A-Za-z0-9_:.+\-\/]+/.exec(src.slice(i, i + 200));
          if (!m) break;
          const word = m[0];
          parts.push(/^\d+$/.test(word) ? word : (strings[word.toLowerCase()] !== undefined ? strings[word.toLowerCase()] : word));
          i += word.length;
        }
        skipWS();
        if (src[i] === '#') { i++; continue; }
        break;
      }
      return parts.join('');
    };
    while (i < n) {
      const at = src.indexOf('@', i);
      if (at < 0) break;
      i = at + 1;
      const tm = /^\s*([A-Za-z]+)\s*([{(])/.exec(src.slice(i, i + 100));
      if (!tm) continue;
      const type = tm[1].toLowerCase();
      const open = tm[2];
      const close = open === '{' ? '}' : ')';
      const groupStart = i + tm[0].length - 1;
      if (type === 'comment') { i = readGroup(src, groupStart, open, close).end; continue; }
      if (type === 'preamble') { i = readGroup(src, groupStart, open, close).end; continue; }
      i = groupStart + 1;
      if (type === 'string') {
        skipWS();
        const km = /^[A-Za-z0-9_:.+\-]+/.exec(src.slice(i));
        if (!km) continue;
        i += km[0].length; skipWS();
        if (src[i] === '=') { i++; strings[km[0].toLowerCase()] = readValue(); }
        skipWS(); if (src[i] === close) i++;
        continue;
      }
      skipWS();
      const keyMatch = /^[^,\s}]*/.exec(src.slice(i));
      const key = keyMatch ? keyMatch[0] : '';
      i += key.length;
      const fields = {};
      const order = [];
      for (;;) {
        skipWS();
        if (src[i] === ',') { i++; skipWS(); }
        if (i >= n || src[i] === close) { i++; break; }
        const fm = /^([A-Za-z0-9_:.+\-]+)\s*=/.exec(src.slice(i, i + 200));
        if (!fm) { const next = src.indexOf(',', i); const end = src.indexOf(close, i); if (end >= 0 && (next < 0 || end < next)) { i = end + 1; break; } if (next < 0) { i = n; break; } i = next + 1; continue; }
        i += fm[0].length;
        const name = fm[1].toLowerCase();
        fields[name] = readValue().replace(/\s+/g, ' ').trim();
        order.push(name);
      }
      entries.push({ type, key, fields, order, index: entries.length });
    }
    return entries;
  }

  function cleanBibText(text) {
    if (!text) return '';
    const r = new Renderer({});
    return r.inline(text.replace(/\{\\?([^{}\\]*)\}/g, (all, inner) => (all.startsWith('{\\') ? all : inner)));
  }

  function splitAuthors(text) {
    if (!text) return [];
    return text.split(/\s+and\s+/i).map(a => a.trim()).filter(Boolean).map(a => {
      if (a.toLowerCase() === 'others') return { full: 'et al.', last: 'et al.' };
      let first = '', last = '';
      if (a.includes(',')) { const p = a.split(','); last = p[0].trim(); first = p.slice(1).join(',').trim(); }
      else if (/^\{.*\}$/.test(a)) { last = a; }
      else { const words = a.split(/\s+/); last = words.pop(); first = words.join(' '); }
      const initials = first.split(/[\s~]+/).filter(Boolean).map(w => w.replace(/^\{?(\\.)?\{?([A-Za-zÀ-ÿ]).*$/, '$2') + '.').join(' ');
      return { full: (initials ? cleanBibText(last) + ', ' + initials : cleanBibText(last)), last: cleanBibText(last) };
    });
  }

  function formatBibEntry(entry) {
    const f = entry.fields;
    const authors = splitAuthors(f.author || f.editor);
    const hasOthers = authors.length > 0 && authors[authors.length - 1].last === 'et al.';
    const named = hasOthers ? authors.slice(0, -1) : authors;
    let authorText;
    if (named.length > 6 || hasOthers) authorText = named.slice(0, 6).map(a => a.full).join(', ') + ', et al.';
    else authorText = named.map(a => a.full).join(named.length === 2 ? ' and ' : ', ');
    const year = f.year || (f.date ? f.date.slice(0, 4) : '');
    const venue = f.journal || f.journaltitle || f.booktitle || f.publisher || f.school || f.institution || f.organization || f.howpublished || '';
    let details = '';
    if (f.volume) details += f.volume;
    if (f.number) details += '(' + escapeHTML(f.number) + ')';
    if (f.pages) details += (details ? ', ' : '') + 'pp. ' + escapeHTML(f.pages.replace(/--/g, '–'));
    const doi = f.doi ? f.doi.replace(/^https?:\/\/(dx\.)?doi\.org\//, '') : '';
    const url = f.url || '';
    return {
      key: entry.key,
      type: entry.type,
      authors: authorText,
      firstAuthor: authors.length ? authors[0].last.replace(/<[^>]+>/g, '') : '',
      year,
      title: cleanBibText(f.title || f.booktitle || ''),
      venue: cleanBibText(venue),
      details,
      doi,
      url,
      note: cleanBibText(f.note || ''),
      abstract: cleanBibText(f.abstract || ''),
      keywords: f.keywords || '',
      fieldCount: entry.order.length
    };
  }

  root.FPLatex = { render, parseBib, formatBibEntry, escapeHTML };
})(typeof window !== 'undefined' ? window : globalThis);
