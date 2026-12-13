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

-- expandtex-build.lua
-- Builds the expanded / collapsed / marked PDFs of an ExpandTeX document.
-- Usage (works on Windows with MiKTeX, Linux and macOS; texlua ships with TeX):
--     texlua expandtex-build.lua document             -> all three PDFs
--     texlua expandtex-build.lua document collapsed   -> only the collapsed one
--     texlua expandtex-build.lua document html         -> only the HTML (runs the expanded PDF first)
--     texlua expandtex-build.lua document --folder     -> everything, HTML as page + resources folder
-- Also: --engine=lualatex (default), --max-passes=N, --clean. Others go to expandtex-html.lua (--single, --folder, --cdn, --math=..., --svg=...).
-- The expanded PDF is always built first, even if only collapsed/marked/html was asked for: it writes the
-- pagination data (document.expx) that the others use for the page ranges.
-- Outputs: document.pdf (expanded), document-collapsed.pdf, document-marked.pdf

local doc = arg[1]
if not doc then
  print("usage: texlua expandtex-build.lua document [expanded|collapsed|marked ...]")
  os.exit(1)
end
doc = doc:gsub("%.tex$", "")

local want = {}
local htmlopts = {}
for i = 2, #arg do
  if arg[i]:sub(1, 2) == "--" then htmlopts[#htmlopts + 1] = arg[i]
  else want[arg[i]] = true end
end
if next(want) == nil then want = { expanded = true, collapsed = true, marked = true, html = true } end
want.expanded = true   -- needed to produce the pagination data

local function read(p) local f = io.open(p, "rb"); if not f then return "" end local d = f:read("a"); f:close(); return d end
local function copy(src, dst)
  local d = read(src)
  local g = assert(io.open(dst, "wb")); g:write(d); g:close()
end

local engine = "lualatex"
local maxpass = 5
local clean = false
local pass_through = {}
for _, o in ipairs(htmlopts) do
  local e = o:match("^%-%-engine=(.+)$")
  local m = o:match("^%-%-max%-passes=(%d+)$")
  if e then engine = e
  elseif m then maxpass = tonumber(m)
  elseif o == "--clean" then clean = true
  else pass_through[#pass_through + 1] = o end
end
htmlopts = pass_through

-- latexmk style: repeat until .aux and .expx stop changing (labels, pages, ranges)
local function run(mode)
  local errors, passes = false, 0
  local prev
  local savedexp = mode ~= "expanded" and read(doc .. ".pdf") or ""   -- protects document.pdf (expanded) from engines that overwrite it
  os.remove(mode == "expanded" and (doc .. ".pdf") or (doc .. "-" .. mode .. ".pdf"))
  repeat
    passes = passes + 1
    local cmd = string.format('%s -interaction=nonstopmode -file-line-error "\\def\\expxoutput{%s}\\input{%s}"',
      engine, mode, doc)
    os.execute(cmd .. (package.config:sub(1, 1) == "\\" and " >nul 2>nul" or " >/dev/null 2>&1"))
    local log = read(doc .. ".log")
    errors = ("\n" .. log):find("\n! ") ~= nil or ("\n" .. log):find("\n[^\n%s:]+%.tex:%d+: ") ~= nil
    local sig = read(doc .. ".aux") .. "\0" .. read(doc .. ".expx")
    local same = (sig == prev)
    prev = sig
    if same and passes >= 2 then break end
  until passes >= maxpass
  -- ExpandTeX (LuaLaTeX) writes document.pdf (expanded), document-collapsed.pdf and document-marked.pdf itself;
  -- with other engines or pdf-suffix=false the collapsed/marked PDF is copied from document.pdf
  local outpdf = mode == "expanded" and (doc .. ".pdf") or (doc .. "-" .. mode .. ".pdf")
  if mode ~= "expanded" and #read(outpdf) == 0 and #read(doc .. ".pdf") > 0 then
    copy(doc .. ".pdf", outpdf)
    if #savedexp > 0 then local g = assert(io.open(doc .. ".pdf", "wb")); g:write(savedexp); g:close() end
  end
  local log = read(doc .. ".log")
  local warns = 0
  for _ in log:gmatch("Package expandtex Warning") do warns = warns + 1 end
  print(string.format("[expandtex] %-10s %s, %d pass(es), %d ExpandTeX warning(s)  ->  %s",
    mode, errors and "WITH ERRORS (see " .. doc .. ".log)" or "ok", passes, warns, outpdf))
  if warns > 0 then
    for w in log:gmatch("Package expandtex Warning:[^\n]*\n[^\n]*") do print("    " .. w:gsub("\n", " ")) end
  end
  return not errors
end

local allok = true
for _, mode in ipairs({ "expanded", "collapsed", "marked" }) do
  if want[mode] then allok = run(mode) and allok end
end

if want.html then
  local dir = (arg[0] or ""):match("^(.*)[/\\][^/\\]*$")
  dir = dir and (dir .. "/") or ""
  local cmd = 'texlua "' .. dir .. 'expandtex-html.lua" ' .. table.concat(htmlopts, " ") .. ' "' .. doc .. '"'
  local r = os.execute(cmd)
  print(string.format("[expandtex] %-10s %s  ->  %s.html", "html", (r == true or r == 0) and "ok" or "WITH ERRORS", doc))
end

if clean then
  for _, ext in ipairs({ "aux", "log", "toc", "out", "bbl", "blg" }) do os.remove(doc .. "." .. ext) end
  print("[expandtex] removed auxiliary files (kept the PDFs, .expx, .expxp and .html)")
end
os.exit(allok and 0 or 1)
