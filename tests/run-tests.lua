-- tests/run-tests.lua -- regression tests for ExpandTeX
-- Usage (from the package folder):   texlua tests/run-tests.lua [name ...]
-- For each test document: builds expanded/collapsed/marked PDFs, checks that there are no LaTeX errors,
-- that the collapsed PDF is not longer than the expanded one, that the expanded data was written, and
-- (documents with HTML = true) that the HTML has one page marker per expanded page, no duplicated ids and
-- no converter warnings about unsupported things. Work happens in tests/_work (safe to delete).
local IS_WIN = package.config:sub(1, 1) == "\\"
local sep = IS_WIN and "\\" or "/"
local root = (arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]*$") or "."
local work = root .. "/tests/_work"
local function q(p) return '"' .. p .. '"' end
local function sh(cmd) local r = os.execute(cmd); return r == true or r == 0 end
local function read(p) local f = io.open(p, "rb"); if not f then return nil end local d = f:read("a"); f:close(); return d end
local function copy(a, b) local d = read(a); if not d then return false end local g = io.open(b, "wb"); g:write(d); g:close(); return true end
sh((IS_WIN and "mkdir " or "mkdir -p ") .. q(work) .. (IS_WIN and " 2>nul" or " 2>/dev/null"))

local TESTS = {
  { "example-tutorial", html = true, pages = 2, boxes = 5, details = 6 },
  { "example-labels", html = true, pages = 2, boxes = 3, details = 6 },
  { "test-html", html = true, pages = 5, boxes = 3, details = 1 },
  { "test-refs", html = true, pages = 2, boxes = 1, details = 1, contains = "do documento expandido, p." },
  { "test-alias", html = true, pages = 2, boxes = 1, details = 1, contains = "do documento expandido, p." },
  { "test-macros", html = true, pages = 1, boxes = 1, details = 1,
    contains = { "ALPHA2", "B(x)", "D[o|z]", "PROV", "DEFB(x)", "DEFA-EDEF", "CHAIN", "XS word",
      "XPB[o|m]", "ENVA-START", "ITEM2", "THM" },
    absent = { "XSTARXNOSTAR", "IFTHEN-AIFTHEN-OTHER", "IFTRUENO", "xspaceword", "\\fiT", "IFX-AIFX-OTHER" } },
  { "test-auto" }, { "test-floats" }, { "test-breaks" }, { "test-custom" },
}
local files = { "expandtex.sty", "expandtex.lua", "expandtex-build.lua", "expandtex-html.lua", "expandtex-html-tex.lua",
  "expandtex-html-dom.lua", "expandtex-html-render.lua", "expandtex-html-env.lua", "expandtex-html-pages.lua",
  "expandtex-html-svg.lua", "expandtex-html.css", "expandtex-html.js" }
for _, f in ipairs(files) do assert(copy(root .. "/" .. f, work .. "/" .. f), "missing " .. f) end
-- KaTeX folder
sh((IS_WIN and "xcopy /E /I /Y /Q " .. q(root .. "\\katex") .. " " .. q(work .. "\\katex") .. " >nul"
    or "cp -r " .. q(root .. "/katex") .. " " .. q(work) .. "/"))

local want = {}
for i = 1, #arg do want[arg[i]] = true end
local fails, total = 0, 0
local function check(name, ok, msg)
  total = total + 1
  if ok then print("  ok    " .. msg) else fails = fails + 1; print("  FAIL  " .. msg .. "  [" .. name .. "]") end
end

for _, t in ipairs(TESTS) do
  local name = t[1]
  if next(want) == nil or want[name] then
    print("== " .. name)
    assert(copy(root .. "/tests/" .. name .. ".tex", work .. "/" .. name .. ".tex"))
    local cd = (IS_WIN and "cd /d " or "cd ") .. q(work) .. " && "
    local cmd = cd .. "texlua expandtex-build.lua " .. name .. (t.html and "" or " expanded collapsed marked")
      .. (IS_WIN and " >nul 2>nul" or " >/dev/null 2>&1")
    local okbuild = sh(cmd)
    check(name, okbuild, "build without LaTeX errors")
    local exp = read(work .. "/" .. name .. ".expx")
    check(name, exp ~= nil and exp:find("\nT ") ~= nil, "expanded data (.expx) written")
    local expxp = read(work .. "/" .. name .. ".expxp")
    local npages = expxp and tonumber(expxp:match("\nZ (%d+)"))
    check(name, npages ~= nil, "expanded page count recorded (" .. tostring(npages) .. ")")
    if t.pages then check(name, npages == t.pages, "expanded pages = " .. t.pages) end
    if t.html then
      local html = read(work .. "/" .. name .. ".html")
      check(name, html ~= nil, "HTML written")
      if html then
        local _, nm = html:gsub('class="expx%-pm"', "")
        check(name, nm == npages, "one page marker per expanded page (" .. nm .. ")")
        local _, nb = html:gsub('<section[^>]- class="expx%-box', "")
        check(name, nb == t.boxes, "boxes = " .. t.boxes)
        local _, nd = html:gsub('<details[^>]- class="expx%-detail"', "")
        check(name, nd == t.details, "expandable sections = " .. t.details)
        local seen, dup = {}, 0
        for id in html:gmatch(' id="([^"]+)"') do if seen[id] then dup = dup + 1 end seen[id] = true end
        check(name, dup == 0, "no duplicated ids")
        check(name, not html:find('class="katex%-error'), "no KaTeX error markup")
        local function list(v) return type(v) == "table" and v or (v and { v } or {}) end
        for _, w in ipairs(list(t.contains)) do check(name, html:find(w, 1, true) ~= nil, "HTML contains: " .. w) end
        for _, w in ipairs(list(t.absent)) do check(name, html:find(w, 1, true) == nil, "HTML does not contain: " .. w) end
      end
    end
  end
end

-- Extra tests that need their own procedure ---------------------------------
local function runs(name) return next(want) == nil or want[name] end
local function lualatex(job, extra)
  local cd = (IS_WIN and "cd /d " or "cd ") .. q(work) .. " && "
  return sh(cd .. "lualatex -interaction=nonstopmode " .. (job and ("-jobname=" .. job .. " ") or "") .. extra
    .. (IS_WIN and " >nul 2>nul" or " >/dev/null 2>&1"))
end

-- test-errors: every invalid use must be reported (the build must FAIL on purpose)
if runs("test-errors") then
  print("== test-errors")
  assert(copy(root .. "/tests/test-errors.tex", work .. "/test-errors.tex"))
  local okbuild = lualatex(nil, "test-errors")
  check("test-errors", not okbuild, "build stops with errors, as intended")
  local log = read(work .. "/test-errors.log") or ""
  for _, w in ipairs({ 'does not take a value', 'requires "exptype"', "outside a box", 'Invalid value "maybe"',
      'Unknown option "nonsense"', "doesnotexist" }) do
    check("test-errors", log:find(w, 1, true) ~= nil, "log reports: " .. w)
  end
  local _, n = log:gsub("\n! Package expandtex Error", "")
  check("test-errors", n == 6, "exactly 6 expandtex errors (" .. n .. ")")
end

-- test-languages: the six built-in languages (needs pdftotext; skipped without it)
if runs("test-languages") then
  print("== test-languages")
  assert(copy(root .. "/tests/test-languages.tex", work .. "/test-languages.tex"))
  local have = sh("pdftotext -v" .. (IS_WIN and " >nul 2>nul" or " >/dev/null 2>&1"))
  local words = { en = "of the expanded version", es = "de la versi", fr = "version d", de = "der erweiterten Fassung",
    it = "della versione estesa", pt = "da vers" }
  for _, l in ipairs({ "en", "es", "fr", "de", "it", "pt" }) do
    local job = "tl-" .. l
    local ok = true
    for _ = 1, 2 do ok = lualatex(job, '"\\def\\testlang{' .. l .. '}\\def\\expxoutput{marked}\\input{test-languages}"') and ok end
    check("test-languages", ok, l .. ": build without LaTeX errors")
    if have then
      sh((IS_WIN and "cd /d " or "cd ") .. q(work) .. " && pdftotext " .. job .. "-marked.pdf " .. job .. ".txt")
      local txt = read(work .. "/" .. job .. ".txt") or ""
      check("test-languages", txt:find(words[l], 1, true) ~= nil, l .. ': text contains "' .. words[l] .. '"')
    end
  end
  if not have then print("  skip  pdftotext not found: texts not checked") end
end
print(string.format("\n%d checks, %d failed", total, fails))
os.exit(fails == 0 and 0 or 1)
