-- Copyright (C) 2026 vcs88
-- Developed in collaboration with Claude (Anthropic).
--
-- This work may be distributed and/or modified under the conditions of the
-- LaTeX Project Public License, either version 1.3c of this license or (at
-- your option) any later version. The latest version of this license is in
-- https://www.latex-project.org/lppl.txt and version 1.3c or later is part of
-- all distributions of LaTeX version 2008-05-04 or later.
--
-- This work has the LPPL maintenance status "maintained".
-- The Current Maintainer of this work is vcs88.
-- This work consists of the files expandtex.sty, expandtex.lua, the build and
-- HTML converter scripts (expandtex-*.lua, .css, .js) and the documentation.

-- expandtex.lua  (ExpandTeX 0.5.0)
-- Pagination data of the EXPANDED document and computation of the page ranges
-- used in the box labels of the collapsed and marked PDFs.
--
-- Data file (<jobname>.expx), written by the output=expanded run:
--   D <id> <box> <parent> <open 0/1> <start-page>       detail (exptype environment)
--   d <id> <end-page>
--   B <id> <parent-box> <start-page>                    box
--   b <id> <end-page>
--   L <key> <page>                                      labels (\label)
--   G <layout signature>                                paper, text block, font
--   T <n-details> <n-boxes>                             totals (detects stale data)
--
-- File for the HTML output (<jobname>.expxp), also written by the expanded run
-- (see expx.export at the end of this file).

local expx = {}

expx.mode    = "expanded"
expx.details = {}      -- [id] = {box=, parent=, open=bool, s=, e=}
expx.boxes   = {}      -- [id] = {parent=, a=, b=}
expx.cites   = {}      -- {key, page} of the citations of the expanded PDF
expx.labels  = {}      -- key -> page (expanded)
expx.total   = nil     -- {nd=, nb=}
expx.loaded  = false

-- counters and stacks of this run
expx.nd, expx.nb = 0, 0
expx.dstack, expx.bstack = {}, {}

local function out(s) tex.sprint(-2, tostring(s)) end

----------------------------------------------------------------------
-- Reading the expanded data
----------------------------------------------------------------------
-- layout signature (paper, text block, font); compared between runs
function expx.layoutcheck(sig)
  if not expx.layout then out(0) return end
  out((expx.layout == sig) and 0 or 1)
end

function expx.load(fname)
  local f = io.open(fname, "r")
  if not f then return end
  for line in f:lines() do
    local t = {}
    for w in line:gmatch("%S+") do t[#t + 1] = w end
    local k = t[1]
    if k == "D" then
      expx.details[tonumber(t[2])] = {
        box = tonumber(t[3]), parent = tonumber(t[4]),
        open = (t[5] == "1"), s = tonumber(t[6]) }
    elseif k == "d" then
      local d = expx.details[tonumber(t[2])]
      if d then d.e = tonumber(t[3]) end
    elseif k == "B" then
      expx.boxes[tonumber(t[2])] = { parent = tonumber(t[3]), a = tonumber(t[4]) }
    elseif k == "b" then
      local b = expx.boxes[tonumber(t[2])]
      if b then b.b = tonumber(t[3]) end
    elseif k == "L" then
      expx.labels[t[2]] = tonumber(t[3])
    elseif k == "K" then
      expx.cites[#expx.cites + 1] = { t[2], t[3] }
    elseif k == "T" then
      expx.total = { nd = tonumber(t[2]), nb = tonumber(t[3]) }
    elseif k == "G" then
      expx.layout = table.concat(t, " ", 2)
    end
  end
  f:close()
  expx.loaded = true
end

----------------------------------------------------------------------
-- Stacks of this run (ids in source order)
----------------------------------------------------------------------
function expx.dbegin(open)
  expx.nd = expx.nd + 1
  local top = expx.dstack[#expx.dstack]
  expx.dstack[#expx.dstack + 1] = {
    id = expx.nd, parent = top and top.id or 0,
    box = expx.bstack[#expx.bstack] or 0, open = (tonumber(open) == 1) }
  out(expx.nd)
end

-- "<box> <parent> <open>" of the current detail (for the D line)
function expx.dinfo()
  local d = expx.dstack[#expx.dstack]
  if not d then out("0 0 0") return end
  out(d.box .. " " .. d.parent .. " " .. (d.open and 1 or 0))
end

function expx.dend() expx.dstack[#expx.dstack] = nil end

function expx.bbegin()
  expx.nb = expx.nb + 1
  expx.bstack[#expx.bstack + 1] = expx.nb
  out(expx.nb)
end

-- id of the parent box of the current box (the one that just opened)
function expx.bparent()
  out(expx.bstack[#expx.bstack - 1] or 0)
end

function expx.bend() expx.bstack[#expx.bstack] = nil end

----------------------------------------------------------------------
-- Page ranges
----------------------------------------------------------------------
local function box_has_ancestor(boxid, anc)
  local b, guard = boxid, 0
  while b and b ~= 0 and guard < 1000 do
    if b == anc then return true end
    local bb = expx.boxes[b]
    b = bb and bb.parent
    guard = guard + 1
  end
  return false
end

local function is_closed(d)
  if expx.mode == "collapsed" then return true end
  if expx.mode == "marked"   then return not d.open end
  return false
end

-- closed and with no closed ancestor (only the outermost counts)
local function outer_closed(d)
  if not is_closed(d) then return false end
  local p, guard = d.parent, 0
  while p and p ~= 0 and guard < 1000 do
    local pd = expx.details[p]
    if not pd then break end
    if is_closed(pd) then return false end
    p = pd.parent
    guard = guard + 1
  end
  return true
end

local function fmt(a, b)
  if a == b then return tostring(a) end
  return a .. "-" .. b
end

-- closed ranges (merged) and total collapsed pages of the box
local function closed_info(id)
  local spans, n = {}, 0
  for did = 1, (expx.total and expx.total.nd or 0) do
    local d = expx.details[did]
    if d and d.s and d.e and box_has_ancestor(d.box, id) and outer_closed(d) then
      spans[#spans + 1] = { d.s, d.e }
    end
  end
  table.sort(spans, function(x, y) return x[1] < y[1] end)
  local merged = {}
  for _, sp in ipairs(spans) do
    local last = merged[#merged]
    if last and sp[1] <= last[2] + 1 then
      if sp[2] > last[2] then last[2] = sp[2] end
    else
      merged[#merged + 1] = { sp[1], sp[2] }
    end
  end
  -- approximation: pages touched by the closed details (end - start + 1),
  -- counted over the already merged ranges so a page is not counted twice
  for _, sp in ipairs(merged) do n = n + (sp[2] - sp[1] + 1) end
  return merged, n
end

-- "1" if this run hides something inside the box (the label is only useful then);
-- "1" too when the data is missing, so the label still shows the "?" warning
function expx.boxhidden(id)
  local b = expx.boxes[tonumber(id)]
  if not b or not b.a or not b.b then out("1") return end
  local merged = closed_info(tonumber(id))
  if #merged > 0 then out("1") else out("0") end
end

function expx.boxrange(id)
  local b = expx.boxes[tonumber(id)]
  if not b or not b.a or not b.b then out("?") return end
  out(fmt(b.a, b.b))
end

function expx.boxn(id)
  local b = expx.boxes[tonumber(id)]
  if not b or not b.a or not b.b then out("?") return end
  local _, n = closed_info(tonumber(id))
  out(n)
end

function expx.boxclosed(id, andword)
  local b = expx.boxes[tonumber(id)]
  if not b or not b.a or not b.b then out("?") return end
  local merged = closed_info(tonumber(id))
  if #merged == 0 then out("-") return end
  local parts = {}
  for i, sp in ipairs(merged) do parts[i] = fmt(sp[1], sp[2]) end
  if #parts == 1 then out(parts[1]) return end
  local last = table.remove(parts)
  out(table.concat(parts, ", ") .. " " .. andword .. " " .. last)
end

-- range and approximate page count of ONE detail (for the label at the collapsed point)
function expx.drange(id)
  local d = expx.details[tonumber(id)]
  if not d or not d.s or not d.e then out("?") return end
  out(fmt(d.s, d.e))
end
function expx.dn(id)
  local d = expx.details[tonumber(id)]
  if not d or not d.s or not d.e then out("?") return end
  out(d.e - d.s + 1)
end

-- 1 if the number of details/boxes differs from the expanded run (stale data)
function expx.stale()
  if not expx.loaded then out("2") return end
  if not expx.total then out("1") return end
  if expx.total.nd ~= expx.nd or expx.total.nb ~= expx.nb then out("1") return end
  out("0")
end

-- "<n-details> <n-boxes>" of this run (T line of the data file)
function expx.counts() out(expx.nd .. " " .. expx.nb) end

-- bibliography back-references of the expanded PDF, written to the aux file (see expandtex.sty)
function expx.replaybr()
  local seen = {}
  for _, c in ipairs(expx.cites) do
    local id = c[1] .. " " .. c[2]
    if not seen[id] then
      seen[id] = true
      tex.sprint("\\csname expx_br_write:nn\\endcsname{" .. c[1] .. "}{" .. c[2] .. "}")
    end
  end
end

function expx.lpage(key)
  local p = expx.labels[key]
  if p then out(p) else out("??") end
end

----------------------------------------------------------------------
-- Box frames (drawn at \shipout time)
--
-- A box does not contain the text: the text flows across real pages. Each box
-- has two invisible markers (open / close) in the vertical flow. In
-- pre_shipout_filter we scan the page body, find the vertical position of the
-- markers and insert a PDF literal with background and borders at the start of
-- the body (drawn before the text, hence behind it).
-- Page break: by default the frame stays OPEN (no bottom on the page that ends
-- and no top on the page that continues; only the sides). With
-- page-break=closed each page piece gets a complete frame.
----------------------------------------------------------------------
local MARK = 7351
expx.frames = {}   -- id -> style (registered when the box opens)
expx.hiddenboxes = {}
expx.active = {}   -- id -> true while the frame crosses pages

local function rgb(s)
  local r, g, b = tostring(s):match("([%d%.]+)[%s,]+([%d%.]+)[%s,]+([%d%.]+)")
  return (r or "0") .. " " .. (g or "0") .. " " .. (b or "0")
end

function expx.bopen(id, x, w, rule, crgb, frgb, dashed, border, lw, lm, rm, pl, pr, pt, pb, pbclosed)
  expx.frames[tonumber(id)] = {
    x = tonumber(x), w = tonumber(w), rule = tonumber(rule),
    c = rgb(crgb), f = rgb(frgb),
    dashed = (tonumber(dashed) == 1), border = (tonumber(border) == 1),
    lw = tonumber(lw), lm = tonumber(lm), rm = tonumber(rm),
    pl = tonumber(pl), pr = tonumber(pr), pt = tonumber(pt), pb = tonumber(pb),
    pbclosed = (tonumber(pbclosed) == 1) }
end

-- box without a frame in this run (hide-in-expanded): the HTML knows about it
function expx.bhidden(id)
  expx.hiddenboxes[tonumber(id)] = true
end

-- kind: 0 opens, 1 closes
function expx.marker(kind, id)
  local n = node.new("whatsit", "user_defined")
  n.user_id = MARK
  n.type = 100
  n.value = tonumber(kind) * 1000000 + tonumber(id)
  node.write(n)
end

local T_HLIST  = node.id("hlist")
local T_VLIST  = node.id("vlist")
local T_RULE   = node.id("rule")
local T_GLUE   = node.id("glue")
local T_KERN   = node.id("kern")
local T_WHATSIT = node.id("whatsit")
local ST_USER  = node.subtype("user_defined")

local function effglue(g, parent)
  if node.effective_glue then return node.effective_glue(g, parent) end
  local w = g.width
  if parent.glue_sign == 1 and g.stretch_order == parent.glue_order then
    w = w + g.stretch * parent.glue_set
  elseif parent.glue_sign == 2 and g.shrink_order == parent.glue_order then
    w = w - g.shrink * parent.glue_set
  end
  return math.floor(w)
end

-- walks the vertical list; y0 = top edge of the box (sp, downwards)
local function scan(box, y0, out)
  local cur = y0
  if not box.list then return end
  for n in node.traverse(box.list) do
    local id = n.id
    if id == T_VLIST then
      scan(n, cur, out)
      cur = cur + n.height + n.depth
    elseif id == T_HLIST then
      cur = cur + n.height + n.depth
    elseif id == T_RULE then
      if n.height > -1000000000 and n.depth > -1000000000 then
        cur = cur + n.height + n.depth
      end
    elseif id == T_GLUE then
      cur = cur + effglue(n, box)
    elseif id == T_KERN then
      cur = cur + n.kern
    elseif id == T_WHATSIT and n.subtype == ST_USER and n.user_id == MARK then
      local v = n.value
      out[#out + 1] = { kind = v // 1000000, id = v % 1000000, y = cur }
    end
  end
end

-- the page body is the vbox of height \textheight
local function findbody(box, th)
  if not box.list then return nil end
  for n in node.traverse(box.list) do
    if n.id == T_VLIST then
      if math.abs(n.height - th) <= 2 then return n end
      local r = findbody(n, th)
      if r then return r end
    elseif n.id == T_HLIST then
      local r = findbody(n, th)
      if r then return r end
    end
  end
  return nil
end

local function bp(sp) return sp * 7200 / 7227 / 65536 end
local function f(x) return string.format("%.3f", x) end

local function frame_literal(fr, ytop, ybot, opened, closed)
  local x0, x1 = bp(fr.x), bp(fr.x + fr.w)
  local yt, yb = -bp(ytop), -bp(ybot)       -- PDF coordinates (upwards)
  local out = { "q" }
  out[#out + 1] = string.format("%s rg %s %s %s %s re f", fr.f, f(x0), f(yb), f(x1 - x0), f(yt - yb))
  if fr.border then
    out[#out + 1] = string.format("%s RG %s w", fr.c, f(bp(fr.rule)))
    out[#out + 1] = fr.dashed and "[3 2] 0 d 0 J" or "[] 0 d 2 J"
    if (opened and closed) or fr.pbclosed then
      out[#out + 1] = string.format("%s %s %s %s re S", f(x0), f(yb), f(x1 - x0), f(yt - yb))
    else
      out[#out + 1] = string.format("%s %s m %s %s l S", f(x0), f(yt), f(x0), f(yb))
      out[#out + 1] = string.format("%s %s m %s %s l S", f(x1), f(yt), f(x1), f(yb))
      if opened then out[#out + 1] = string.format("%s %s m %s %s l S", f(x0), f(yt), f(x1), f(yt)) end
      if closed then out[#out + 1] = string.format("%s %s m %s %s l S", f(x0), f(yb), f(x1), f(yb)) end
    end
  end
  out[#out + 1] = "Q"
  return table.concat(out, " ")
end

----------------------------------------------------------------------
-- Text of each page (for the HTML output)
--
-- The HTML inherits the pagination of the expanded PDF. To know where each page
-- starts in the text, we store, per page, the accumulated number of characters
-- (a-z, 0-9, no accents) and the beginning of the first text of the page.
-- Only paragraph lines that are direct children of the page body count
-- (floats, footnotes and inner boxes are left out).
----------------------------------------------------------------------
local T_GLYPH = node.id("glyph")
local T_DISC  = node.id("disc")
local T_MATH  = node.id("math")

local NORM = {}   -- code -> ASCII letters without accents (Latin-1, T1 and Latin Extended-A)
do
  local function rng(a, b, s) for c = a, b do NORM[c] = s end end
  local function fill(base)
    rng(base,     base + 5, "a"); NORM[base + 6] = "ae"; NORM[base + 7] = "c"
    rng(base + 8, base + 11, "e"); rng(base + 12, base + 15, "i")
  end
  fill(0xC0); fill(0xE0)
  NORM[0xD0] = "d"; NORM[0xD1] = "n"; rng(0xD2, 0xD6, "o"); NORM[0xD8] = "o"
  rng(0xD9, 0xDC, "u"); NORM[0xDD] = "y"; NORM[0xDE] = "th"; NORM[0xDF] = "ss"
  NORM[0xF0] = "d"; NORM[0xF1] = "n"; rng(0xF2, 0xF6, "o"); NORM[0xF8] = "o"
  rng(0xF9, 0xFC, "u"); NORM[0xFD] = "y"; NORM[0xFE] = "th"
  rng(0x100, 0x105, "a"); rng(0x106, 0x10D, "c"); rng(0x10E, 0x111, "d")
  rng(0x112, 0x11B, "e"); rng(0x11C, 0x123, "g"); rng(0x124, 0x127, "h")
  rng(0x128, 0x131, "i"); NORM[0x132] = "ij"; NORM[0x133] = "ij"; rng(0x134, 0x135, "j")
  rng(0x136, 0x138, "k"); rng(0x139, 0x142, "l"); rng(0x143, 0x14B, "n")
  rng(0x14C, 0x151, "o"); NORM[0x152] = "oe"; NORM[0x153] = "oe"; rng(0x154, 0x159, "r")
  rng(0x15A, 0x161, "s"); rng(0x162, 0x167, "t"); rng(0x168, 0x173, "u")
  rng(0x174, 0x175, "w"); rng(0x176, 0x178, "y"); rng(0x179, 0x17E, "z"); NORM[0x17F] = "s"
  NORM[0xFB00] = "ff"; NORM[0xFB01] = "fi"; NORM[0xFB02] = "fl"; NORM[0xFB03] = "ffi"
  NORM[0xFB04] = "ffl"; NORM[0xFB05] = "st"; NORM[0xFB06] = "st"
end

local function glyph_norm(n)
  local comp = n.components
  if comp then
    local acc = {}
    for c in node.traverse(comp) do
      if c.id == T_GLYPH then acc[#acc + 1] = glyph_norm(c) end
    end
    return table.concat(acc)
  end
  local c = n.char
  if c >= 97 and c <= 122 then return string.char(c) end
  if c >= 48 and c <= 57 then return string.char(c) end
  if c >= 65 and c <= 90 then return string.char(c + 32) end
  return NORM[c] or ""
end

local function line_text(list, acc)
  local inmath = 0
  for n in node.traverse(list) do
    local id = n.id
    if id == T_MATH then
      if n.subtype == 0 then inmath = inmath + 1
      elseif inmath > 0 then inmath = inmath - 1 end
    elseif inmath == 0 then
      if id == T_GLYPH then acc[#acc + 1] = glyph_norm(n)
      elseif id == T_DISC then
        if n.replace then line_text(n.replace, acc) end
      elseif id == T_HLIST then
        if n.list then line_text(n.list, acc) end
      end
    end
  end
end

expx.pages = {}      -- seq -> { n = \c@page counter, cum = chars before the page, key = beginning }
expx.chars = 0
local KEYLEN = 40

local function record_page(body)
  local acc = {}
  if body and body.list then
    for n in node.traverse(body.list) do
      if n.id == T_HLIST and n.subtype == 1 and n.list then line_text(n.list, acc) end
    end
  end
  local s = table.concat(acc)
  expx.pages[#expx.pages + 1] = { n = tex.count[0], cum = expx.chars, key = s:sub(1, KEYLEN) }
  expx.chars = expx.chars + #s
end

function expx.shipout(head)
  local th = tex.dimen.textheight
  local body = findbody(head, th)
  if expx.mode == "expanded" then record_page(body) end
  if not body or not body.list then return true end
  local marks = {}
  scan(body, 0, marks)
  local ev, ids = {}, {}
  for id in pairs(expx.active) do ev[id] = ev[id] or {}; ids[#ids + 1] = id end
  for _, m in ipairs(marks) do
    if expx.frames[m.id] then
      if not ev[m.id] then ev[m.id] = {}; ids[#ids + 1] = m.id end
      if m.kind == 0 then ev[m.id].open = m.y; expx.active[m.id] = true
      else ev[m.id].close = m.y end
    end
  end
  if #ids == 0 then return true end
  table.sort(ids)
  local parts = {}
  for _, id in ipairs(ids) do
    local fr, e = expx.frames[id], ev[id]
    if fr then
      local ytop = e.open or 0
      local ybot = e.close or body.height
      parts[#parts + 1] = frame_literal(fr, ytop, ybot, e.open ~= nil, e.close ~= nil)
      if e.close then expx.active[id] = nil end
    end
  end
  if #parts > 0 then
    local lit = node.new("whatsit", "pdf_literal")
    lit.mode = 0
    lit.data = table.concat(parts, " ")
    body.list = node.insert_before(body.list, body.list, lit)
  end
  return true
end

----------------------------------------------------------------------
-- Export for the HTML output: <jobname>.expxp (expanded run only)
--
--   V 1                       format version
--   F <pt>                    document font size
--   lang <code>               language of the texts (en, es, fr, de, it, pt)
--   X <key> <template>        label texts (templates with #1 #2 #3, in LaTeX)
--   N <environment> <name>    environment name for untitled sections
--   S <id> hidden             box without frame (hide-in-expanded)
--   S <id> key=value ...      resolved box style (lengths in TeX pt)
--   P <seq> <n> <cum> <key>   page: counter, characters before it, start of its text
--   Z <pages> <characters>    totals
----------------------------------------------------------------------
expx.lang = "en"
expx.envnames = {}
function expx.regenv(name) expx.envnames[#expx.envnames + 1] = name end

local TPL_KEYS = { "boxlabel", "boxlabel1", "boxlabelm", "boxlabelm1",
                   "detlabel", "detlabel1", "ref", "pagemark" }

local function oneline(s) return (tostring(s):gsub("[\r\n]+", " ")) end

function expx.export(fsize)
  if expx.mode ~= "expanded" then return end
  local f = io.open(tex.jobname .. ".expxp", "w")
  if not f then return end
  f:write("V 1\n")
  f:write("F ", tostring(fsize or "10"), "\n")
  f:write("lang ", expx.lang, "\n")
  for _, k in ipairs(TPL_KEYS) do
    local m = token.get_macro("expx_t_" .. k .. ":nnn")
    if m then f:write("X ", k, " ", oneline(m), "\n") end
  end
  local seen = {}
  for _, e in ipairs(expx.envnames) do
    if not seen[e] then
      seen[e] = true
      local m = token.get_macro("expx_name_" .. e .. ":")
      if m then f:write("N ", e, " ", oneline(m), "\n") end
    end
  end
  local function pt(sp) return string.format("%.3f", (sp or 0) / 65536) end
  local function col(s) return (tostring(s):gsub("%s+", ",")) end
  local ids, mark = {}, {}
  for id in pairs(expx.frames) do if not mark[id] then mark[id] = true; ids[#ids + 1] = id end end
  for id in pairs(expx.hiddenboxes) do if not mark[id] then mark[id] = true; ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local fr = expx.frames[id]
    if expx.hiddenboxes[id] or not fr then
      f:write("S ", id, " hidden\n")
    else
      f:write(string.format(
        "S %d border=%d dashed=%d rule=%s color=%s fill=%s lw=%s lm=%s rm=%s pl=%s pr=%s pt=%s pb=%s\n",
        id, fr.border and 1 or 0, fr.dashed and 1 or 0, pt(fr.rule), col(fr.c), col(fr.f),
        pt(fr.lw), pt(fr.lm), pt(fr.rm), pt(fr.pl), pt(fr.pr), pt(fr.pt), pt(fr.pb)))
    end
  end
  for i, p in ipairs(expx.pages) do
    f:write(string.format("P %d %d %d %s\n", i, p.n, p.cum, p.key ~= "" and p.key or "-"))
  end
  f:write(string.format("Z %d %d\n", #expx.pages, expx.chars))
  f:close()
end

-- PDF file name: the expanded PDF is <jobname>.pdf; the collapsed and marked ones are <jobname>-collapsed.pdf and
-- <jobname>-marked.pdf, so the three never overwrite each other. pdf-suffix=false keeps <jobname>.pdf for all.
expx.pdfsuffix = true
function expx.outname(name)
  if expx.pdfsuffix and expx.mode and expx.mode ~= "expanded" and name == tex.jobname .. ".pdf" then
    return tex.jobname .. "-" .. expx.mode .. ".pdf"
  end
  return name
end
if luatexbase and luatexbase.add_to_callback and luatexbase.callbacktypes
   and luatexbase.callbacktypes.find_output_file then
  luatexbase.add_to_callback("find_output_file", expx.outname, "expandtex")
end
if luatexbase and luatexbase.add_to_callback then
  luatexbase.add_to_callback("pre_shipout_filter", expx.shipout, "expandtex")
else
  callback.register("pre_shipout_filter", expx.shipout)
end

return expx
