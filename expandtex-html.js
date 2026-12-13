/* ExpandTeX HTML 0.5.0 -- interactive navigation */
(function () {
  "use strict";
  var C = window.EXPX || { ui: {}, tpl: {}, pages: 0 };
  var U = C.ui || {};
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  var live = $("#expx-live");
  function say(t) { if (live) { live.textContent = ""; setTimeout(function () { live.textContent = t; }, 30); } }
  function fmt(s, a) { return String(s).replace(/#(\d)/g, function (m, i) { return a[+i - 1] != null ? a[+i - 1] : m; }); }
  function norm(s) { return s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase(); }

  /* ---------------- math ---------------- */
  var MACROS = { "\\bm": "\\boldsymbol{#1}", "\\mathscr": "\\mathcal{#1}", "\\mathbbm": "\\mathbb{#1}",
    "\\ensuremath": "#1", "\\qedhere": "", "\\nobreak": "", "\\allowbreak": "", "\\hfill": "\\quad",
    "\\mathds": "\\mathbb{#1}", "\\dfrac": "\\dfrac{#1}{#2}" };
  delete MACROS["\\dfrac"];
  function inClosed(el) {
    for (var p = el.parentElement; p; p = p.parentElement) if (p.tagName === "DETAILS" && !p.open) return true;
    return false;
  }
  function renderMath(root) {
    root = root || document;
    if (C.math === "mathjax") {
      if (window.MathJax && MathJax.typesetPromise) MathJax.typesetPromise($$(".expx-math", root)).catch(function () {});
      return;
    }
    if (!window.katex) return;
    $$(".expx-math", root).forEach(function (el) {
      if (el.classList.contains("rendered") || el.getAttribute("data-svg") || inClosed(el)) return;
      var tex = el.getAttribute("data-tex"), disp = el.getAttribute("data-display") === "1";
      var out = document.createElement("span");
      try {
        katex.render(tex, out, { displayMode: disp, throwOnError: false, strict: "ignore", trust: false, macros: Object.assign({}, MACROS), output: "htmlAndMathml" });
        el.appendChild(out);
        el.classList.add("rendered");
        if (out.querySelector(".katex-error")) el.classList.add("expx-math-bad");
      } catch (e) { /* keep the source text */ }
    });
  }

  /* ---------------- box labels ---------------- */
  function range(a, b) { return a === b ? String(a) : a + "–" + b; }
  function outermostClosed(box) {
    var res = [];
    $$("details.expx-detail", box).forEach(function (d) {
      if (d.open) return;
      for (var p = d.parentElement; p && p !== box; p = p.parentElement) if (p.tagName === "DETAILS" && !p.open) return;
      res.push(d);
    });
    return res;
  }
  function updateBoxLabels() {
    $$("section.expx-box").forEach(function (box) {
      var lab = $(".expx-boxlabel", box);
      if (!lab) return;
      var a = +box.dataset.start, b = +box.dataset.end;
      if (isNaN(a)) return;
      var closed = outermostClosed(box);
      var all = $$("details.expx-detail", box).filter(function (d) {
        for (var p = d.parentElement; p && p !== box; p = p.parentElement) if (p.tagName === "DETAILS") return false;
        return true;
      });
      // a box without expandable sections has nothing to report
      if (!all.length) { lab.style.display = "none"; return; }
      var html;
      if (!closed.length) {
        html = (a === b ? U.page : U.pages) + " " + range(a, b);
      } else {
        var n = 0, rs = [];
        closed.forEach(function (d) { var s = +d.dataset.start, e = +d.dataset.end; n += e - s + 1; rs.push(range(s, e)); });
        var allClosed = all.every(function (d) { return !d.open; });
        var key = (allClosed ? "boxlabel" : "boxlabelm") + (b === a ? "1" : "");
        var tpl = C.tpl[key];
        var joiner = " " + (C.joiner || "and") + " ";
        var list = rs.length > 1 ? rs.slice(0, -1).join(", ") + joiner + rs[rs.length - 1] : rs[0];
        html = tpl ? fmt(tpl, [range(a, b), n, list]) : (U.pages + " " + range(a, b));
      }
      if (lab.innerHTML !== html) lab.innerHTML = html;
    });
  }
  function updateXnotes() {
    $$("a.expx-xref").forEach(function (a) {
      var note = a.nextElementSibling;
      while (note && !note.classList.contains("expx-xnote")) note = note.nextElementSibling;
      if (!note) return;
      var t = target(a.getAttribute("href"));
      note.hidden = !(t && inClosed(t));
    });
  }

  /* ---------------- open / navigate / back ---------------- */
  function target(href) {
    if (!href || href.charAt(0) !== "#" || href.length < 2) return null;
    try { return document.getElementById(decodeURIComponent(href.slice(1))); } catch (e) { return null; }
  }
  function openAncestors(el) {
    var opened = [];
    for (var p = el.parentElement; p; p = p.parentElement)
      if (p.tagName === "DETAILS" && !p.open) { p.open = true; opened.push(p); }
    if (opened.length) { renderMath(document); updateBoxLabels(); updateXnotes(); }
    return opened;
  }
  var trail = [];   // stack of {y, opened}
  var back = $("#expx-back");
  function pushTrail(opened) {
    trail.push({ y: window.scrollY, opened: opened || [] });
    if (back) back.hidden = false;
  }
  function flash(el) {
    var f = el.tagName === "DETAILS" ? el : el;
    f.classList.remove("expx-hit"); void f.offsetWidth; f.classList.add("expx-hit");
  }
  function goTo(el, opts) {
    opts = opts || {};
    var opened = openAncestors(el);
    if (opts.keepTrail !== false) pushTrail(opened);
    el.scrollIntoView({ block: "center", behavior: "instant" });
    flash(el);
    if (!el.hasAttribute("tabindex")) el.setAttribute("tabindex", "-1");
    try { el.focus({ preventScroll: true }); } catch (e) {}
    say(U.opened ? U.opened : "");
  }
  function goBack() {
    var t = trail.pop();
    if (!t) return;
    t.opened.forEach(function (d) { d.open = false; });
    updateBoxLabels(); updateXnotes();
    window.scrollTo({ top: t.y, behavior: "instant" });
    if (!trail.length && back) back.hidden = true;
  }
  if (back) back.addEventListener("click", goBack);

  document.addEventListener("click", function (ev) {
    var a = ev.target.closest && ev.target.closest("a[href^='#']");
    if (!a || ev.defaultPrevented || ev.ctrlKey || ev.metaKey || ev.shiftKey) return;
    var t = target(a.getAttribute("href"));
    if (!t) return;
    if (a.classList.contains("expx-fnback")) { ev.preventDefault(); t.scrollIntoView({ block: "center" }); return; }
    ev.preventDefault();
    goTo(t);
    try { if (history.replaceState) history.replaceState(null, "", "#" + t.id); } catch (e) { /* previews (about:srcdoc) forbid it */ }
    if (a.closest("#expx-toc")) closeToc();
  });

  /* ---------------- go to page ---------------- */
  var form = $("#expx-goto-form");
  function goPage(n) {
    n = Math.max(1, Math.min(C.pages || n, n));
    var m = document.getElementById("expx-p" + n);
    if (!m) return false;
    var opened = openAncestors(m);
    pushTrail(opened);
    var r = m.getBoundingClientRect();
    window.scrollTo({ top: window.scrollY + r.top - 110, behavior: "instant" });
    flash(m);
    say(U.page + " " + n);
    return true;
  }
  if (form) form.addEventListener("submit", function (e) {
    e.preventDefault();
    var v = parseInt($("#expx-goto").value, 10);
    if (v) goPage(v);
  });

  /* ---------------- buttons ---------------- */
  function allDetails() { return $$("details.expx-detail"); }
  var initial = allDetails().map(function (d) { return d.open; });
  function afterToggle() { renderMath(document); updateBoxLabels(); updateXnotes(); }
  var b1 = $("#expx-expand"), b2 = $("#expx-collapse"), b3 = $("#expx-reset");
  if (b1) b1.addEventListener("click", function () { allDetails().forEach(function (d) { d.open = true; }); afterToggle(); say(U.all_open || ""); });
  if (b2) b2.addEventListener("click", function () { allDetails().forEach(function (d) { d.open = false; }); afterToggle(); say(U.all_closed || ""); });
  if (b3) b3.addEventListener("click", function () { allDetails().forEach(function (d, i) { d.open = initial[i]; }); afterToggle(); });
  document.addEventListener("toggle", function (e) {
    if (e.target && e.target.tagName === "DETAILS") afterToggle();
  }, true);

  /* ---------------- side contents ---------------- */
  var toc = $("#expx-toc"), tbtn = $("#expx-toc-btn");
  function closeToc() { if (toc) toc.classList.remove("open"); if (tbtn) tbtn.setAttribute("aria-expanded", "false"); }
  if (tbtn) tbtn.addEventListener("click", function () {
    var o = toc.classList.toggle("open"); tbtn.setAttribute("aria-expanded", o ? "true" : "false");
  });

  /* ---------------- current page ---------------- */
  var where = $("#expx-where");
  var markers = $$(".expx-pm");
  var ticking = false;
  function updateWhere() {
    ticking = false;
    var cur = null;
    for (var i = 0; i < markers.length; i++) {
      var m = markers[i];
      if (!m.getClientRects().length) continue;
      if (m.getBoundingClientRect().top <= 120) cur = m; else break;
    }
    var n = cur ? cur.dataset.page : (markers.length ? "1" : "");
    if (where && n) where.textContent = U.page + " " + n + " " + (U.of || "/") + " " + C.pages;
  }
  window.addEventListener("scroll", function () { if (!ticking) { ticking = true; requestAnimationFrame(updateWhere); } }, { passive: true });

  /* ---------------- search ---------------- */
  var q = $("#expx-q"), cnt = $("#expx-count"), panel = $("#expx-results");
  var textNodesCache = null, hits = [], cur = -1, marks = [];
  function textNodes() {
    var w = document.createTreeWalker($("#expx-main"), NodeFilter.SHOW_TEXT, {
      acceptNode: function (n) {
        var p = n.parentElement;
        if (!p || !n.nodeValue.trim()) return NodeFilter.FILTER_REJECT;
        if (p.closest(".expx-math-src,.expx-math,.expx-pm,script,style,.katex,.expx-xnote")) return NodeFilter.FILTER_REJECT;
        return NodeFilter.FILTER_ACCEPT;
      }
    });
    var res = [], n;
    while ((n = w.nextNode())) res.push(n);
    return res;
  }
  function clearMarks() {
    marks.forEach(function (m) { var p = m.parentNode; if (!p) return; p.replaceChild(document.createTextNode(m.textContent), m); p.normalize(); });
    marks = [];
  }
  function pageOf(el) {
    var best = "1", pms = markers;
    for (var i = 0; i < pms.length; i++) {
      var pos = pms[i].compareDocumentPosition(el);
      if (pos & Node.DOCUMENT_POSITION_FOLLOWING || pms[i] === el) best = pms[i].dataset.page; else break;
    }
    return best;
  }
  function snippet(node, idx, len) {
    var t = node.nodeValue, a = Math.max(0, idx - 30), b = Math.min(t.length, idx + len + 40);
    return (a > 0 ? "…" : "") + t.slice(a, b).replace(/\s+/g, " ") + (b < t.length ? "…" : "");
  }
  function search(term) {
    clearMarks(); hits = []; cur = -1;
    panel.innerHTML = "";
    var nt = norm(term.trim());
    if (nt.length < 2) { panel.hidden = true; cnt.textContent = ""; return; }
    textNodes().forEach(function (node) {
      var t = norm(node.nodeValue);   // normalizing keeps the length in most cases
      if (t.length !== node.nodeValue.length) return;
      var from = 0, i;
      while ((i = t.indexOf(nt, from)) >= 0) { hits.push({ node: node, i: i, len: nt.length }); from = i + nt.length; }
    });
    // mark from back to front, per node, so indices stay valid
    var byNode = new Map();
    hits.forEach(function (h) { if (!byNode.has(h.node)) byNode.set(h.node, []); byNode.get(h.node).push(h); });
    byNode.forEach(function (list, node) {
      var cl = inClosed(node.parentElement);
      list.slice().reverse().forEach(function (h) {
        var r = node.splitText(h.i); r.splitText(h.len);
        var m = document.createElement("mark"); m.className = "expx-mark";
        r.parentNode.replaceChild(m, r); m.appendChild(r);
        h.mark = m; h.closed = cl; marks.push(m);
        node = node;
      });
    });
    hits.forEach(function (h) { h.page = h.mark ? pageOf(h.mark) : "?"; });
    cnt.textContent = hits.length ? hits.length + " " + (hits.length === 1 ? U.result : U.results) : U.no_results;
    var ol = document.createElement("ol");
    hits.slice(0, 200).forEach(function (h, k) {
      var li = document.createElement("li"), bt = document.createElement("button");
      bt.type = "button";
      var pg = document.createElement("span"); pg.className = "pg"; pg.textContent = U.page + " " + h.page;
      bt.appendChild(pg);
      bt.appendChild(document.createTextNode(h.mark.textContent));
      var sn = document.createElement("span"); sn.className = "closed";
      sn.textContent = h.closed ? " (" + U.closed_note + ")" : "";
      bt.appendChild(sn);
      bt.addEventListener("click", function () { show(k); });
      li.appendChild(bt); ol.appendChild(li);
    });
    panel.appendChild(ol);
    panel.hidden = !hits.length;
    if (hits.length) say(hits.length + " " + (hits.length === 1 ? U.result : U.results));
    else say(U.no_results);
  }
  function show(k) {
    if (!hits.length) return;
    cur = (k + hits.length) % hits.length;
    marks.forEach(function (m) { m.classList.remove("cur"); });
    var h = hits[cur];
    openAncestors(h.mark);
    h.mark.classList.add("cur");
    h.mark.scrollIntoView({ block: "center", behavior: "instant" });
  }
  var timer;
  if (q) {
    q.addEventListener("input", function () { clearTimeout(timer); timer = setTimeout(function () { search(q.value); }, 180); });
    q.addEventListener("keydown", function (e) {
      if (e.key === "Enter") { e.preventDefault(); if (!hits.length) search(q.value); show(e.shiftKey ? cur - 1 : cur + 1); }
      else if (e.key === "Escape") { q.value = ""; search(""); q.blur(); }
    });
  }
  document.addEventListener("keydown", function (e) {
    var tag = (e.target.tagName || "").toLowerCase();
    if (e.key === "/" && tag !== "input" && tag !== "textarea") { e.preventDefault(); q && q.focus(); q && q.select(); }
    else if (e.key === "Escape") { if (panel && !panel.hidden) panel.hidden = true; closeToc(); }
    else if (e.key === "Backspace" && e.altKey) { e.preventDefault(); goBack(); }
  });
  document.addEventListener("click", function (e) {
    if (panel && !panel.hidden && !panel.contains(e.target) && e.target !== q) panel.hidden = true;
  });

  /* ---------------- click hint in the labels ---------------- */
  function hints() {
    $$("details.expx-detail > summary").forEach(function (sm) {
      var d = sm.parentElement, h = sm.querySelector(".expx-hint");
      if (!h) { h = document.createElement("span"); h.className = "expx-hint"; sm.appendChild(h); }
      var t = d.open ? U.hint_close : U.hint_open;
      h.textContent = t ? "(" + t + ")" : "";
      sm.title = t || "";
    });
  }
  document.addEventListener("toggle", hints, true);

  /* ---------------- start ---------------- */
  function safeHash() { try { return location.hash; } catch (e) { return ""; } }
  function start() {
    renderMath(document);
    updateBoxLabels(); updateXnotes(); updateWhere(); hints();
    if (safeHash()) { var t = target(safeHash()); if (t) { openAncestors(t); setTimeout(function () { t.scrollIntoView({ block: "center" }); }, 50); } }
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start); else start();
  window.EXPX_API = { goPage: goPage, search: function (s) { if (q) q.value = s; search(s); }, back: goBack };
})();
