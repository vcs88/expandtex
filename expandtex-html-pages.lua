-- expandtex-html-pages.lua
-- ExpandTeX 0.5.0 -- places the page markers of the expanded PDF in the HTML.
--
-- Idea: for each page of the expanded PDF, TeX exported (a) how many a-z/0-9
-- characters (no accents, no math) precede it and (b) the beginning of the
-- first text of the page. The converter builds the same "text stream" from the
-- HTML (everything that is not math, table, figure or interface label) and looks for
-- that beginning in the stream, choosing the occurrence closest to the estimate
-- (accumulated characters * stream size / total). Each marker is inserted at the
-- start of the word found.
local P = {}

----------------------------------------------------------------------
-- normalization (same as expandtex.lua: lowercase ASCII, no accents)
----------------------------------------------------------------------
local NORM = {}
do
  local function rng(a, b, s) for c = a, b do NORM[c] = s end end
  local function fill(base)
    rng(base, base + 5, "a"); NORM[base + 6] = "ae"; NORM[base + 7] = "c"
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

local function norm_cp(c)
  if c >= 97 and c <= 122 then return string.char(c) end
  if c >= 48 and c <= 57 then return string.char(c) end
  if c >= 65 and c <= 90 then return string.char(c + 32) end
  return NORM[c]
end
P.norm_cp = norm_cp

-- returns the normalized string and, for each normalized character, the starting byte
-- of the source character
local function normalize(s)
  local out, map = {}, {}
  local n = 0
  local ok = pcall(function()
    for pos, cp in utf8.codes(s) do
      local r = norm_cp(cp)
      if r then
        for k = 1, #r do
          n = n + 1
          out[n] = r:sub(k, k)
          map[n] = pos
        end
      end
    end
  end)
  if not ok then
    -- text with invalid UTF-8: ASCII only
    out, map, n = {}, {}, 0
    for pos = 1, #s do
      local r = norm_cp(s:byte(pos))
      if r then n = n + 1; out[n] = r; map[n] = pos end
    end
  end
  return table.concat(out), map
end
P.normalize = normalize

local function is_wordchar(cp)
  if cp >= 48 and cp <= 57 then return true end
  if cp >= 65 and cp <= 90 then return true end
  if cp >= 97 and cp <= 122 then return true end
  if cp >= 0xC0 and cp <= 0x24F and cp ~= 0xD7 and cp ~= 0xF7 then return true end
  if cp >= 0x300 and cp <= 0x36F then return true end
  if cp == 0x2019 then return false end
  return false
end

-- start of the word containing byte bi (or bi if it is already at the start)
local function word_start(text, bi)
  local i = bi
  while i > 1 do
    local prev = utf8.offset(text, -1, i)
    if not prev then break end
    local cp = utf8.codepoint(text, prev)
    if is_wordchar(cp) then i = prev else break end
  end
  return i
end

----------------------------------------------------------------------
-- text stream
----------------------------------------------------------------------
local SKIPTAG = { script = true, style = true }

local function collect(root)
  local segs, parts = {}, {}
  local total = 0
  local function rec(node)
    if node.nostream then return end
    if node.text then
      local s, map = normalize(node.text)
      if #s > 0 then
        segs[#segs + 1] = { node = node, start = total, len = #s, map = map }
        parts[#parts + 1] = s
        total = total + #s
      end
    elseif node.c and not SKIPTAG[node.tag or ""] then
      for _, ch in ipairs(node.c) do
        ch.parent = node
        rec(ch)
      end
    end
  end
  rec(root)
  return segs, table.concat(parts), total
end

----------------------------------------------------------------------
-- search
----------------------------------------------------------------------
local function find_all(hay, needle, limit)
  local res, init = {}, 1
  while true do
    local a = hay:find(needle, init, true)
    if not a then break end
    res[#res + 1] = a - 1                 -- 0-based offset
    init = a + 1
    if limit and #res >= limit then break end
  end
  return res
end

local VARIANTS = {
  { 0, 40 }, { 0, 28 }, { 0, 20 }, { 2, 24 }, { 4, 24 }, { 6, 22 }, { 0, 14 }, { 3, 14 }, { 0, 9 },
}

-- looks for the page: returns the offset (0-based) and the method
local function locate(hay, key, est, minoff)
  for vi, v in ipairs(VARIANTS) do
    local skip, len = v[1], v[2]
    local sub = key:sub(skip + 1, skip + len)
    if #sub >= 8 or (#sub >= 5 and #sub == #key - skip) then
      local occ = find_all(hay, sub, 5000)
      local best, bd
      for _, o in ipairs(occ) do
        local off = o - skip
        if off < 0 then off = 0 end
        if off > minoff then
          local d = math.abs(off - est)
          if not bd or d < bd then best, bd = off, d end
        end
      end
      if best then
        return best, (vi == 1) and "key" or ("key~" .. vi), bd
      end
    end
  end
  return nil
end

----------------------------------------------------------------------
-- placement
----------------------------------------------------------------------
-- pages: list of {n=number, cum=, key=} (page order); totalchars: TeX total
-- make_marker(n) -> HTML element of the marker
function P.place(root, pages, totalchars, make_marker, opts)
  opts = opts or {}
  local segs, hay, nc = collect(root)
  local report = { matched = 0, exact = 0, estimated = 0, pages = #pages, nc = nc, nt = totalchars, rows = {} }
  if #segs == 0 or #pages == 0 then return report end
  local ratio = (totalchars and totalchars > 0) and (nc / totalchars) or 1
  local offs = {}
  local prev = -1
  for idx, pg in ipairs(pages) do
    local off, how, dist
    if idx == 1 then off, how = 0, "start"
    else
      local est = math.floor(pg.cum * ratio + 0.5)
      if pg.key and pg.key ~= "-" and pg.key ~= "" then
        off, how, dist = locate(hay, pg.key, est, prev)
        if off and dist and dist > 0.3 * nc and nc > 2000 then
          report.rows[#report.rows + 1] = { page = pg.n, note = "far match ignored (" .. dist .. ")" }
          off = nil
        end
      end
      if not off then
        off, how = math.max(est, prev + 1), "est"
        report.estimated = report.estimated + 1
      else
        report.matched = report.matched + 1
        if how == "key" then report.exact = report.exact + 1 end
      end
      if off >= nc then off = nc - 1 end
      if off <= prev then off = prev + 1 end
      if off >= nc then off = nc - 1 end
    end
    offs[idx] = off
    prev = off
    report.rows[#report.rows + 1] = { page = pg.n, off = off, how = how,
      est = (idx > 1) and math.floor(pg.cum * ratio + 0.5) or 0 }
  end
  -- converts offset -> (segment, byte)
  local function seg_for(off)
    local lo, hi = 1, #segs
    while lo < hi do
      local mid = (lo + hi + 1) // 2
      if segs[mid].start <= off then lo = mid else hi = mid - 1 end
    end
    return segs[lo]
  end
  local inserts = {}   -- seg -> list of {byte=, page=}
  for idx, pg in ipairs(pages) do
    local off = offs[idx]
    local seg = seg_for(off)
    local k = off - seg.start
    local text = seg.node.text
    local bi
    if k >= seg.len then bi = #text + 1 else bi = seg.map[k + 1] or 1 end
    if idx > 1 then bi = word_start(text, bi) end
    if idx == 1 then bi = 1 end
    inserts[seg] = inserts[seg] or {}
    table.insert(inserts[seg], { byte = bi, page = pg.n })
  end
  -- inserts (from the end to the start inside each text node)
  for seg, list in pairs(inserts) do
    table.sort(list, function(a, b)
      if a.byte ~= b.byte then return a.byte < b.byte end
      return a.page < b.page
    end)
    local node = seg.node
    local parent = node.parent
    if parent and parent.c then
      local pos
      for i, ch in ipairs(parent.c) do if ch == node then pos = i; break end end
      if pos then
        local new = {}
        local text, last = node.text, 1
        for _, ins in ipairs(list) do
          if ins.byte > last then
            new[#new + 1] = { text = text:sub(last, ins.byte - 1) }
            last = ins.byte
          end
          new[#new + 1] = make_marker(ins.page)
        end
        if last <= #text then new[#new + 1] = { text = text:sub(last) } end
        table.remove(parent.c, pos)
        for k, nn in ipairs(new) do table.insert(parent.c, pos + k - 1, nn); nn.parent = parent end
      end
    end
  end
  return report
end

return P
