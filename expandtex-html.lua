#!/usr/bin/env texlua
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

-- expandtex-html.lua  --  ExpandTeX 0.5.0
-- Converts a LaTeX document that uses ExpandTeX into an HTML page:
--   * boxes and expandable sections (exptype) become <section> and <details>
--   * page markers of the expanded PDF are always visible, with a tick at the break point
--   * math with KaTeX; figures and hard formulas can become TeX-made SVG
--   * search, references that open the target section, a link back, keyboard and screen reader support
--
-- Usage:   texlua expandtex-html.lua [options] document[.tex]
--          (first compile the document with output=expanded: see expandtex-build.lua)
-- Options: --single        one file (CSS, JS, KaTeX and fonts embedded)   [default]
--          --folder        .html file + resources folder (<name>-files/)
--          --cdn           KaTeX/MathJax loaded from a CDN (small file)
--          --math=katex|mathjax|svg    math engine (svg = everything as TeX-made SVG)
--          --svg=auto|force|off        TikZ/PDF figures as SVG (auto: if the tools exist)
--          --out=FILE      output HTML file name
--          --lang=xx       language of the texts (en, es, fr, de, it, pt); default: the PDF's
--          --no-markers    no page markers
--          --verbose       shows how each page was placed
--          --help

if kpse and kpse.set_program_name then pcall(kpse.set_program_name, "texlua") end
local script = arg and arg[0] or "expandtex-html.lua"
local dir = script:match("^(.*)[/\\][^/\\]*$")
dir = dir and (dir .. "/") or ""
if not io.open(dir .. "expandtex-html-tex.lua", "r") then
  local ok, found = pcall(kpse.find_file, "expandtex-html-tex.lua", "tex")
  if found then dir = found:match("^(.*)[/\\][^/\\]*$") .. "/" end
end

local T = dofile(dir .. "expandtex-html-tex.lua")
local D = dofile(dir .. "expandtex-html-dom.lua")
local PG = dofile(dir .. "expandtex-html-pages.lua")
local SVG = dofile(dir .. "expandtex-html-svg.lua")

local E, TXT, RAW, append = D.E, D.T, D.RAW, D.append
local trim = T.trim
local warn = T.warn

local IS_WIN = package.config:sub(1, 1) == "\\"

----------------------------------------------------------------------
-- arguments
----------------------------------------------------------------------
local opts = { mode = "single", math = "katex", svg = "auto", markers = true }
local docname
for _, a in ipairs(arg) do
  local k, v = a:match("^%-%-([%w%-]+)=(.*)$")
  if k then opts[k] = v
  elseif a == "--single" then opts.mode = "single"
  elseif a == "--folder" then opts.mode = "folder"
  elseif a == "--cdn" then opts.mode = "cdn"
  elseif a == "--no-markers" then opts.markers = false
  elseif a == "--verbose" then opts.verbose = true
  elseif a == "--help" or a == "-h" then opts.help = true
  elseif a:sub(1, 2) ~= "--" then docname = a end
end
if opts.help or not docname then
  io.write([[
expandtex-html 0.5.0 -- LaTeX + ExpandTeX -> HTML
usage: texlua expandtex-html.lua [options] document[.tex]
  --single | --folder | --cdn      one file (default) | html + files folder | CDN for KaTeX
  --math=katex|mathjax|svg         math engine (svg: all math as TeX-made SVG)
  --svg=auto|force|off             TikZ/PDF figures as SVG (needs latex+dvisvgm or pdftocairo)
  --out=FILE  --lang=xx  --no-markers  --verbose
Compile the document with output=expanded first (texlua expandtex-build.lua DOC expanded).
]])
  os.exit(opts.help and 0 or 1)
end
if opts.mode == "single" and opts.single then opts.mode = "single" end

docname = docname:gsub("%.tex$", "")
local base = docname:match("([^/\\]+)$")
local srcdir = T.dirname(docname)
local function inSrc(name) return (srcdir == "." and "" or (srcdir .. "/")) .. name end

local function fail(msg)
  io.stderr:write("expandtex-html: error: ", msg, "\n")
  os.exit(1)
end

----------------------------------------------------------------------
-- TeX data: .aux, .expx, .expxp, .bbl
----------------------------------------------------------------------
local function load_aux(path)
  local aux = { labels = {}, bibcite = {} }
  local s = T.read_file(path)
  if not s then return aux end
  for key, rest in s:gmatch("\\newlabel%s*{([^}]*)}%s*(%b{})") do
    local first = rest:sub(2, -2):match("^%s*(%b{})")
    if first then
      local num = first:sub(2, -2)
      num = num:gsub("\\relax%s*", ""):gsub("\\protect%s*", ""):gsub("\\textup%s*", "")
      num = num:gsub("[{}]", "")
      aux.labels[key] = { num = trim(num) }
    end
  end
  for key, val in s:gmatch("\\bibcite%s*{([^}]*)}%s*(%b{})") do
    local inner = val:sub(2, -2)
    local nb = inner:match("^{([^{}]*)}")        -- natbib: {{num}{year}{{author}}...}
    aux.bibcite[key] = trim(nb or inner)
  end
  return aux
end

local function load_expx(path)
  local ex = { details = {}, boxes = {}, labels = {}, total = nil }
  local f = io.open(path, "r")
  if not f then return nil end
  for line in f:lines() do
    local t = {}
    for w in line:gmatch("%S+") do t[#t + 1] = w end
    local k = t[1]
    if k == "D" then
      ex.details[tonumber(t[2])] = { box = tonumber(t[3]), parent = tonumber(t[4]),
                                     open = (t[5] == "1"), s = tonumber(t[6]) }
    elseif k == "d" then
      local d = ex.details[tonumber(t[2])]
      if d then d.e = tonumber(t[3]) end
    elseif k == "B" then
      ex.boxes[tonumber(t[2])] = { parent = tonumber(t[3]), a = tonumber(t[4]) }
    elseif k == "b" then
      local b = ex.boxes[tonumber(t[2])]
      if b then b.b = tonumber(t[3]) end
    elseif k == "L" then ex.labels[t[2]] = tonumber(t[3])
    elseif k == "T" then ex.total = { nd = tonumber(t[2]), nb = tonumber(t[3]) } end
  end
  f:close()
  return ex
end

local function load_expxp(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local x = { X = {}, N = {}, S = {}, P = {}, F = 10, lang = nil, Z = nil }
  for line in f:lines() do
    local k, rest = line:match("^(%S+)%s*(.*)$")
    if k == "F" then x.F = tonumber(rest) or 10
    elseif k == "lang" then x.lang = trim(rest)
    elseif k == "X" then
      local key, tpl = rest:match("^(%S+)%s+(.*)$")
      if key then x.X[key] = tpl end
    elseif k == "N" then
      local env, name = rest:match("^(%S+)%s+(.*)$")
      if env then x.N[env] = name end
    elseif k == "S" then
      local id, r = rest:match("^(%d+)%s+(.*)$")
      if id then
        if trim(r) == "hidden" then x.S[tonumber(id)] = "hidden"
        else
          local st = {}
          for kk, vv in r:gmatch("(%w+)=(%S+)") do st[kk] = vv end
          x.S[tonumber(id)] = st
        end
      end
    elseif k == "P" then
      local seq, n, cum, key = rest:match("^(%d+)%s+(%-?%d+)%s+(%d+)%s+(%S+)")
      if seq then x.P[tonumber(seq)] = { n = tonumber(n), cum = tonumber(cum), key = key } end
    elseif k == "Z" then
      local np, nc = rest:match("^(%d+)%s+(%d+)")
      x.Z = { pages = tonumber(np), chars = tonumber(nc) }
    end
  end
  f:close()
  return x
end

local expx = load_expx(inSrc(base) .. ".expx")
if not expx then
  -- the .expx sits next to the .tex (or in the working directory)
  expx = load_expx(base .. ".expx")
end
local expxp = load_expxp(docname .. ".expxp") or load_expxp(base .. ".expxp")
if not expx or not expxp then
  fail("data from the expanded PDF run not found (" .. base .. ".expx / " .. base .. ".expxp).\n" ..
       "  Compile first with output=expanded, e.g.:  texlua expandtex-build.lua " .. base .. " expanded\n" ..
       "  (it needs ExpandTeX 0.5.0 or newer; older versions do not write the .expxp file)")
end
local aux = load_aux(docname .. ".aux")
if not next(aux.labels) then aux = load_aux(base .. ".aux") end
local bbl = T.read_file(docname .. ".bbl") or T.read_file(base .. ".bbl")

----------------------------------------------------------------------
-- source: macros, preamble
----------------------------------------------------------------------
local srcpath = docname .. ".tex"
local f0 = io.open(srcpath, "rb")
if not f0 then srcpath = base .. ".tex"; f0 = io.open(srcpath, "rb") end
if not f0 then fail("cannot read " .. docname .. ".tex") end
f0:close()
T.verbstore = T.verbstore or {}
local src = T.read_source(srcpath)
if not src then fail("cannot read " .. srcpath) end

local defs, envs = {}, {}
src = T.collect_macros(src, defs, envs)

-- default expandable environments (same as the package) + \expxenv{..}
local expandable = {}
local default_list = { "theorem", "lemma", "proposition", "corollary", "definition", "remark", "example",
  "proof", "claim", "conjecture", "notation", "property", "fact", "observation", "exercise", "problem",
  "solution", "note", "axiom", "assumption", "hypothesis" }
local expandable_list = {}
local function add_expandable(name)
  if not expandable[name] then expandable[name] = true; expandable_list[#expandable_list + 1] = name end
end
for _, n in ipairs(default_list) do add_expandable(n) end
for name in src:gmatch("\\expxenv%s*{([^}]*)}") do add_expandable(trim(name)) end

-- \newenvironment environments that are expandable must not be expanded as macros
local envdefs = {}
for name in pairs(expandable) do
  if envs[name] then envdefs[name] = envs[name]; envs[name] = nil end
end

src = src:gsub("\\string\\(%a+)", "\\textbackslash{}%1")
src = src:gsub("\\xspace%f[^%a]", "\3")
src = T.expand(src, defs, envs)
-- \xspace markers: a space, except before punctuation or a closing brace
src = src:gsub("\3([%.,;:!%?%)%]}'\"~\\])", "%1"):gsub("\3", " ")

local pre, body = src:match("^(.-)\\begin%s*{document}(.*)\\end%s*{document}")
if not pre then
  pre = ""
  body = src
  warn("nodoc", "\\begin{document} not found; converting the whole file")
end

-- class, packages, expandtex options
local class, classopts = "article", ""
do
  local o, c = pre:match("\\documentclass%s*(%b[])%s*{([^}]*)}")
  if c then class, classopts = c, o:sub(2, -2)
  else
    local c2 = pre:match("\\documentclass%s*{([^}]*)}")
    if c2 then class = c2 end
  end
  class = trim(class)
end
local hasChapter = ({ book = true, report = true, memoir = true, scrbook = true, scrreprt = true,
                      amsbook = true, ctexbook = true, ctexrep = true })[class] or false

local packages = {}
for optpart, names in pre:gmatch("\\usepackage%s*(%b[])%s*(%b{})") do
  for nm in names:sub(2, -2):gmatch("[^,%s]+") do packages[nm] = optpart:sub(2, -2) end
end
for names in pre:gmatch("\\usepackage%s*(%b{})") do
  for nm in names:sub(2, -2):gmatch("[^,%s]+") do packages[nm] = packages[nm] or "" end
end

local autolevels = {}
local expopts = packages.expandtex or ""
do
  local lv = expopts:match("boxes%s*=%s*(%b{})")
          or expopts:match("boxes%s*=%s*([%w]+)")
  if lv then
    for w in lv:gmatch("%a+") do
      local idx = ({ chapter = 1, section = 2, subsection = 3, subsubsection = 4 })[w]
      if idx then autolevels[idx] = true end
    end
  end
end

-- language: from the PDF (exported); --lang overrides
local lang = opts.lang or expxp.lang or "en"
if not D.UI[lang] then lang = "en" end

-- theorems
local theorems = {}
local numberwithin = {}
do
  local style = "plain"
  local pos = 1
  local KW = { newtheorem = true, theoremstyle = true, numberwithin = true, declaretheorem = true }
  while true do
    local a, b, name = src:find("\\(%a+)", pos)
    if not a then break end
    pos = b + 1
    if KW[name] then
      if name == "theoremstyle" then
        local v = T.read_arg(src, b + 1)
        style = trim(v)
      elseif name == "numberwithin" then
        local c1, j = T.read_arg(src, b + 1)
        local c2 = T.read_arg(src, j)
        numberwithin[trim(c1)] = trim(c2)
      elseif name == "newtheorem" then
        local j = b + 1
        local star = false
        if src:sub(j, j) == "*" then star = true; j = j + 1 end
        local nm, j2 = T.read_arg(src, j)
        local shared, j3 = T.read_opt(src, j2)
        local title, j4 = T.read_arg(src, j3)
        local within, j5 = T.read_opt(src, j4)
        nm = trim(nm)
        if nm ~= "" then
          theorems[nm] = { title = title, counter = shared and trim(shared) or nm,
                           within = within and trim(within) or nil, style = style, star = star }
          if not shared and not star and within then numberwithin[nm] = trim(within) end
        end
        pos = j5
      end
    end
  end
  -- shared counters inherit the "within" of the original counter
  for nm, t in pairs(theorems) do
    if t.counter ~= nm and theorems[t.counter] then t.within = theorems[t.counter].within end
  end
end
for name in pairs(theorems) do T.ENVSIG[name] = { "[" } end
for name in pairs(expandable) do if not T.ENVSIG[name] then T.ENVSIG[name] = { "[" } end end
T.ENVSIG.proof = { "[" }
-- name of the short form of \expxref: package option ref-alias=<name> (default xref; none = no alias)
local refalias = "xref"
do
  local a = expopts:match("ref%-alias%s*=%s*{?%s*([%a]+)")
  if a then refalias = a end
  if refalias == "none" or refalias == "false" then refalias = nil end
  if refalias then T.SIG[refalias] = { "k" } end
end

-- title, author, date (preamble)
local function pre_arg(cmd)
  local a, b = pre:find("\\" .. cmd .. "%s*{")
  if not a then return nil end
  local s = T.read_arg(pre, b)
  return s
end
local title_raw, author_raw, date_raw = pre_arg("title"), pre_arg("author"), pre_arg("date")
local secnumdepth = tonumber(pre:match("\\setcounter%s*{secnumdepth}%s*{(%-?%d+)}"))

----------------------------------------------------------------------
-- lipsum, figures, bibliography
----------------------------------------------------------------------
local lipsum_cache
local function lipsum()
  if lipsum_cache then return lipsum_cache end
  lipsum_cache = {}
  local p = kpse and kpse.find_file("lipsum.ltd.tex", "tex") or nil
  if not p then warn("lipsum", "lipsum.ltd.tex not found; \\lipsum text will be empty"); return lipsum_cache end
  local s = T.read_file(p) or ""
  local n = 0
  for a in s:gmatch("\\NewLipsumPar%s*{") do end
  local pos = 1
  while true do
    local a, b = s:find("\\NewLipsumPar%s*{", pos)
    if not a then break end
    local e = T.match_brace(s, b)
    if not e then break end
    local text = s:sub(b + 1, e - 1)
    text = text:gsub("^%%[^\n]*\n", ""):gsub("%%[^\n]*", "")
    n = n + 1
    lipsum_cache[n] = trim(text)
    pos = e + 1
  end
  return lipsum_cache
end

-- image paths
local gpaths = { "" }
do
  local gp = pre:match("\\graphicspath%s*(%b{})")
  if gp then for p in gp:sub(2, -2):gmatch("{([^}]*)}") do gpaths[#gpaths + 1] = p end end
end

-- resources written to the folder (folder mode)
local assets = {}
local assetdir = (opts.out and opts.out:gsub("%.html?$", "") or base) .. "-files"
local function ensure_dir(p)
  if lfs and lfs.mkdir then lfs.mkdir(p) else os.execute((IS_WIN and 'mkdir "' or 'mkdir -p "') .. p .. '"' .. (IS_WIN and " 2>nul" or " 2>/dev/null")) end
end

local b64tab
local chars_one = {}
for c in ("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):gmatch(".") do chars_one[#chars_one + 1] = c end
local function base64(data)
  if not b64tab then
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    b64tab = {}
    for i = 0, 4095 do
      b64tab[i] = chars:sub((i >> 6) + 1, (i >> 6) + 1) .. chars:sub((i & 63) + 1, (i & 63) + 1)
    end
  end
  local out, n = {}, #data
  local i = 1
  while i + 2 <= n do
    local a, b, c = data:byte(i, i + 2)
    local v = (a << 16) | (b << 8) | c
    out[#out + 1] = b64tab[v >> 12] .. b64tab[v & 4095]
    i = i + 3
  end
  local rest = n - i + 1
  if rest == 1 then
    local a = data:byte(i)
    local v = a << 16
    out[#out + 1] = b64tab[v >> 12] .. "=="
  elseif rest == 2 then
    local a, b = data:byte(i, i + 1)
    local v = (a << 16) | (b << 8)
    out[#out + 1] = b64tab[v >> 12] .. chars_one[((v >> 6) & 63) + 1] .. "="
  end
  return table.concat(out)
end

local MIME = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif",
               svg = "image/svg+xml", webp = "image/webp" }

local function file_exists(p) local f = io.open(p, "rb"); if f then f:close(); return true end return false end
local function find_graphic(name)
  local exts = { "", ".png", ".jpg", ".jpeg", ".svg", ".gif", ".webp", ".pdf", ".eps", ".PNG", ".JPG" }
  for _, gp in ipairs(gpaths) do
    for _, e in ipairs(exts) do
      local p = inSrc(gp .. name .. e)
      if file_exists(p) and not p:match("/$") then return p, (e ~= "" and e or name:match("%.(%w+)$") or ""):lower():gsub("^%.", "") end
    end
  end
  return nil
end

local function embed_asset(path, ext, name)
  local data = T.read_file and nil
  local f = io.open(path, "rb")
  if not f then return nil end
  data = f:read("a"); f:close()
  if opts.mode == "folder" then
    ensure_dir(assetdir)
    local dest = assetdir .. "/" .. (name:gsub("[^%w%._%-]", "_")) .. "." .. ext
    local out = io.open(dest, "wb")
    if out then out:write(data); out:close() end
    return (assetdir:match("([^/\\]+)$")) .. "/" .. dest:match("([^/\\]+)$")
  end
  return "data:" .. (MIME[ext] or "application/octet-stream") .. ";base64," .. base64(data)
end

local graphic_cache = {}
local function graphic(name)
  if graphic_cache[name] ~= nil then
    local g = graphic_cache[name]
    if g then return g[1], g[2] end
    return nil
  end
  local path, ext = find_graphic(name)
  local res
  if path then
    if MIME[ext] then
      if ext == "svg" and opts.mode ~= "folder" then
        local data = T.read_file(path)
        if data and #data < 400000 then
          data = data:gsub("<%?xml.-%?>", ""):gsub("<!DOCTYPE.->", "")
          res = { data, "svg-inline" }
        end
      end
      if not res then res = { embed_asset(path, ext, (name:gsub("[/\\]", "_")):gsub("%.%w+$", "")), "img" } end
    elseif ext == "pdf" or ext == "eps" then
      local svgtext = SVG.convert_file(path, ext, opts)
      if svgtext then res = { svgtext, "svg-inline" } else
        warn("gfx:" .. name, "could not convert '" .. name .. "' to SVG (needs dvisvgm or pdftocairo); showing a placeholder")
      end
    end
  else
    warn("gfx:" .. name, "image '" .. name .. "' not found")
  end
  graphic_cache[name] = res or false
  if res then return res[1], res[2] end
end

----------------------------------------------------------------------
-- texts exported by TeX (label templates)
----------------------------------------------------------------------
local texts = expxp.X
local function labelpage(key) return expx.labels[key] end

----------------------------------------------------------------------
-- conversion
----------------------------------------------------------------------
local conv = {
  refalias = refalias,
  dir = dir, lang = lang, defs = defs, envdefs = envdefs, theorems = theorems, numberwithin = numberwithin,
  hasChapter = hasChapter, secnumdepth = secnumdepth, autolevels = autolevels,
  expandable = expandable_list, expx = expx, expxp = expxp, aux = aux, bbl = bbl, texts = texts,
  envnames = expxp.N, labelpage = labelpage, lipsum = lipsum, graphic = graphic,
  title = title_raw and T.parse(title_raw) or nil, author = author_raw and T.parse(author_raw) or nil,
  date = date_raw and T.parse(date_raw) or nil, opts = opts,
}
SVG.preamble = (function()
  local keep = {}
  for opt, names in pre:gmatch("\\usepackage%s*(%b[])%s*(%b{})") do
    if not names:find("expandtex") and not names:find("hyperref") then keep[#keep + 1] = "\\usepackage" .. opt .. names end
  end
  for names in pre:gmatch("\\usepackage%s*(%b{})") do
    if not names:find("expandtex") and not names:find("hyperref") then keep[#keep + 1] = "\\usepackage" .. names end
  end
  return table.concat(keep, "\n") .. "\n\\usepackage{amsmath,amssymb}\n"
end)()
conv.rawsvg = function(name, code) return SVG.convert_source(code, name, opts) end
conv.mathsvg = function(tex, display) return SVG.convert_math(tex, display, opts) end
local S = dofile(dir .. "expandtex-html-render.lua")(conv, T, D)

local nodes = T.parse(body)
S.render(nodes)
S.autobox_close_to(0)
while #S.boxstack > 0 do S.close_box() end

-- totals check
if expx.total then
  if expx.total.nd ~= S.ndet or expx.total.nb ~= S.nbox then
    warn("totals", string.format(
      "the converter found %d boxes and %d expandable sections, but the PDF run had %d and %d; " ..
      "page ranges may be wrong (check unsupported macros or recompile with output=expanded)",
      S.nbox, S.ndet, expx.total.nb, expx.total.nd))
  end
end

S.resolve()

-- contents in the body
local tocnav = S.toc_place
local fnsec = S.finish_notes()
if fnsec then append(S.root, fnsec) end
if tocnav then
  local h = E("h2", { class = "expx-sec expx-contents-title" })
  local cn = defs.contentsname
  if cn then S.with_inline(h, function() S.render(T.parse(cn.body)) end) else append(h, TXT(S.ui.contents)) end
  append(tocnav, h)
  append(tocnav, S.build_toc())
  tocnav.nostream = nil
end

----------------------------------------------------------------------
-- page markers
----------------------------------------------------------------------
local pagemark_tpl = texts.pagemark or "p. #1"
local function make_marker(n)
  local m = E("span", { class = "expx-pm", id = "expx-p" .. n, ["data-page"] = n, role = "note",
                        ["aria-label"] = S.ui.page .. " " .. n })
  local lab = E("span", { class = "expx-pm-n", ["aria-hidden"] = "true" })
  S.render_template(lab, pagemark_tpl, { tostring(n) })
  append(m, lab)
  return m
end

local report
if opts.markers then
  local pages = {}
  for i = 1, #expxp.P do pages[i] = expxp.P[i] end
  report = PG.place(S.root, pages, expxp.Z and expxp.Z.chars or 0, make_marker, opts)
  if opts.verbose then
    io.stderr:write(string.format("pages: %d  matched: %d (exact %d)  estimated: %d  stream: %d chars (TeX: %d)\n",
      report.pages, report.matched, report.exact, report.estimated, report.nc, report.nt or 0))
    for _, r in ipairs(report.rows) do
      io.stderr:write(string.format("  p.%-3s %-7s offset %-7s est %s %s\n", tostring(r.page), tostring(r.how),
        tostring(r.off), tostring(r.est), r.note or ""))
    end
  end
end

----------------------------------------------------------------------
-- page assembly
----------------------------------------------------------------------
local ui = S.ui
local function read_bin(p) local f = io.open(p, "rb"); if not f then return nil end local d = f:read("a"); f:close(); return d end
local function read_asset(name)
  local p = dir .. name
  local s = T.read_file(p)
  if not s then
    local k = kpse and kpse.find_file(name, "tex")
    if k then s = T.read_file(k) end
  end
  return s
end

local function plain_title()
  if conv.title then return S.plain_text(conv.title) end
  return base
end

-- configuration for the JavaScript
local function template_html(tpl)
  if not tpl then return "" end
  local el = E("span")
  S.with_inline(el, function() S.render(T.parse(tpl)) end)
  return D.to_html(el)
end
local cfg = {
  lang = lang, math = opts.math, pages = expxp.Z and expxp.Z.pages or #expxp.P,
  ui = {}, tpl = {},
}
for _, k in ipairs({ "page", "pages", "expand_all", "collapse_all", "reset", "goto_page", "go", "search",
                     "search_ph", "results", "result", "no_results", "back", "skip", "toc", "current_page",
                     "hint_close", "hint_open", "of", "closed_note", "opened", "all_open", "all_closed", "close", "toggle_toc" }) do
  cfg.ui[k] = ui[k]
end
for _, k in ipairs({ "boxlabel", "boxlabel1", "boxlabelm", "boxlabelm1", "ref", "pagemark" }) do
  if texts[k] then cfg.tpl[k] = template_html(texts[k]) end
end
cfg.joiner = (lang == "es" and "y") or (lang == "fr" and "et")
             or (lang == "de" and "und") or (lang == "it" and "e") or (lang == "pt" and "e") or "and"

local css = read_asset("expandtex-html.css") or ""
local js = read_asset("expandtex-html.js") or ""
if css == "" or js == "" then fail("expandtex-html.css / expandtex-html.js not found next to the script") end

-- KaTeX
local katex_js, katex_css = "", ""
local head_extra, tail_extra = {}, {}
local function copy_file(src_p, dest_p)
  local f = io.open(src_p, "rb"); if not f then return false end
  local d = f:read("a"); f:close()
  local o = io.open(dest_p, "wb"); if not o then return false end
  o:write(d); o:close()
  return true
end
local use_katex = (opts.math == "katex")
if use_katex then
  if opts.mode == "cdn" then
    head_extra[#head_extra + 1] = '<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.css">'
    tail_extra[#tail_extra + 1] = '<script src="https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.js"></script>'
  else
    local kj = read_asset("katex/katex.min.js")
    local kc = read_asset("katex/katex.min.css")
    if not kj or not kc then
      warn("katex", "katex/ folder not found next to the script; math will not be rendered (use --cdn)")
    elseif opts.mode == "folder" then
      ensure_dir(assetdir); ensure_dir(assetdir .. "/katex"); ensure_dir(assetdir .. "/katex/fonts")
      local kdir = dir .. "katex/"
      copy_file(kdir .. "katex.min.js", assetdir .. "/katex/katex.min.js")
      copy_file(kdir .. "katex.min.css", assetdir .. "/katex/katex.min.css")
      for font in kc:gmatch("fonts/([%w_%-]+%.woff2)") do
        copy_file(kdir .. "fonts/" .. font, assetdir .. "/katex/fonts/" .. font)
      end
      local rel = assetdir:match("([^/\\]+)$")
      head_extra[#head_extra + 1] = '<link rel="stylesheet" href="' .. rel .. '/katex/katex.min.css">'
      tail_extra[#tail_extra + 1] = '<script src="' .. rel .. '/katex/katex.min.js"></script>'
    else
      -- embedded fonts (woff2 only) in base64
      local seen = {}
      kc = kc:gsub(',url%(fonts/[%w_%-]+%.woff%) format%("woff"%)', ""):gsub(',url%(fonts/[%w_%-]+%.ttf%) format%("truetype"%)', "")
      kc = kc:gsub("url%(fonts/([%w_%-]+%.woff2)%)", function(font)
        local fp = dir .. "katex/fonts/" .. font
        local data = read_bin(fp)
        if not data then
          local k = kpse and kpse.find_file("katex/fonts/" .. font, "tex")
          data = k and read_bin(k)
        end
        if not data then return "url(fonts/" .. font .. ")" end
        return "url(data:font/woff2;base64," .. base64(data) .. ")"
      end)
      katex_css, katex_js = kc, kj
    end
  end
elseif opts.math == "mathjax" then
  tail_extra[#tail_extra + 1] = '<script>window.MathJax={tex:{inlineMath:[["\\\\(","\\\\)"]],displayMath:[["\\\\[","\\\\]"]]},startup:{typeset:false}};</script>'
  tail_extra[#tail_extra + 1] = '<script async src="https://cdn.jsdelivr.net/npm/mathjax@3.2.2/es5/tex-chtml.js"></script>'
end

-- side contents
local side_toc = S.build_toc()

local article_html = D.to_html(S.root)
local sections = {}
local function add(s) sections[#sections + 1] = s end

local langattr = lang
add("<!DOCTYPE html>\n<html lang=\"" .. langattr .. "\">\n<head>\n<meta charset=\"utf-8\">\n")
add('<meta name="viewport" content="width=device-width, initial-scale=1">\n')
add('<meta name="generator" content="ExpandTeX 0.5.0">\n')
add("<title>" .. D.esc(plain_title()) .. "</title>\n")
if opts.mode == "folder" then
  ensure_dir(assetdir)
  local o = io.open(assetdir .. "/expandtex-html.css", "wb"); o:write(css); o:close()
  local o2 = io.open(assetdir .. "/expandtex-html.js", "wb"); o2:write(js); o2:close()
  local rel = assetdir:match("([^/\\]+)$")
  add('<link rel="stylesheet" href="' .. rel .. '/expandtex-html.css">\n')
else
  if katex_css ~= "" then add("<style>\n" .. katex_css .. "\n</style>\n") end
  add("<style>\n" .. css .. "\n</style>\n")
end
for _, h in ipairs(head_extra) do add(h .. "\n") end
add("</head>\n<body class=\"expx\">\n")
add('<a class="expx-skip" href="#expx-main">' .. D.esc(ui.skip) .. "</a>\n")
add('<header class="expx-bar" role="banner">\n')
add('  <button type="button" id="expx-toc-btn" class="expx-btn" aria-controls="expx-toc" aria-expanded="false">☰ <span>' ..
    D.esc(ui.toggle_toc) .. "</span></button>\n")
add('  <div class="expx-search" role="search"><label class="expx-sr" for="expx-q">' .. D.esc(ui.search) ..
    '</label><input id="expx-q" type="search" autocomplete="off" placeholder="' .. D.esca(ui.search_ph) ..
    '"><span id="expx-count" class="expx-count"></span></div>\n')
add('  <form class="expx-goto" id="expx-goto-form"><label for="expx-goto">' .. D.esc(ui.goto_page) ..
    '</label><input id="expx-goto" type="number" min="1" max="' .. cfg.pages ..
    '" inputmode="numeric"><button type="submit" class="expx-btn">' .. D.esc(ui.go) .. "</button></form>\n")
add('  <div class="expx-actions"><button type="button" id="expx-expand" class="expx-btn">' .. D.esc(ui.expand_all) ..
    '</button><button type="button" id="expx-collapse" class="expx-btn">' .. D.esc(ui.collapse_all) ..
    '</button><button type="button" id="expx-reset" class="expx-btn">' .. D.esc(ui.reset) .. "</button></div>\n")
add('  <span id="expx-where" class="expx-where"></span>\n')
add("</header>\n")
add('<div class="expx-layout">\n')
add('<nav id="expx-toc" class="expx-toc" aria-label="' .. D.esca(ui.toc) .. '">\n<h2>' .. D.esc(ui.toc) .. "</h2>\n" ..
    D.to_html(side_toc) .. "\n</nav>\n")
add('<main id="expx-main" tabindex="-1">\n' .. article_html .. "\n</main>\n")
add("</div>\n")
add('<aside id="expx-results" class="expx-results" aria-label="' .. D.esca(ui.search) .. '" hidden></aside>\n')
add('<div id="expx-live" class="expx-sr" role="status" aria-live="polite"></div>\n')
add('<button type="button" id="expx-back" class="expx-back" hidden>↩ ' .. D.esc(ui.back) .. "</button>\n")
add("<script>window.EXPX=" .. D.json(cfg) .. ";</script>\n")
if katex_js ~= "" then add("<script>\n" .. katex_js .. "\n</script>\n") end
for _, t in ipairs(tail_extra) do add(t .. "\n") end
if opts.mode == "folder" then
  local rel = assetdir:match("([^/\\]+)$")
  add('<script src="' .. rel .. '/expandtex-html.js"></script>\n')
else
  add("<script>\n" .. js .. "\n</script>\n")
end
add("</body>\n</html>\n")

local outname = opts.out or (docname .. ".html")
local out = io.open(outname, "wb")
if not out then fail("cannot write " .. outname) end
out:write(table.concat(sections))
out:close()
io.write("expandtex-html: wrote ", outname, " (", opts.mode, ", ", tostring(S.nbox), " boxes, ",
  tostring(S.ndet), " expandable sections, ", tostring(cfg.pages), " pages)\n")
