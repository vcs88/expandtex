-- expandtex-html-render.lua
-- ExpandTeX 0.5.0 -- LaTeX -> HTML converter: node tree -> HTML tree.
-- Part 1: state, text, styles, commands, math, sections, references.
-- (environments, boxes, tables and floats are in expandtex-html-env.lua)
--
-- return function(conv, T, D) -> S      conv = input data (see expandtex-html.lua)

return function(conv, T, D)
  local S = {}
  local E, TXT, RAW, append = D.E, D.T, D.RAW, D.append
  local parse = T.parse
  local warn = T.warn
  local trim = T.trim

  S.conv, S.T, S.D = conv, T, D
  S.lang = conv.lang or "en"
  S.ui = D.ui(S.lang)
  local ui = S.ui
  local defs = conv.defs or {}

  ----------------------------------------------------------------------
  -- counters and numbering
  ----------------------------------------------------------------------
  local cnt, within = {}, {}
  S.cnt, S.within = cnt, within
  S.hasChapter = conv.hasChapter
  S.appendix = false
  S.secnumdepth = conv.secnumdepth or (conv.hasChapter and 2 or 3)
  if conv.hasChapter then
    within.section = "chapter"
    for _, c in ipairs({ "equation", "figure", "table" }) do within[c] = "chapter" end
  end
  within.subsection = "section"; within.subsubsection = "subsection"
  within.paragraph = "subsubsection"; within.subparagraph = "paragraph"
  for k, v in pairs(conv.numberwithin or {}) do within[k] = v end
  S.theorems = conv.theorems or {}

  local function alph(n, upper)
    if n < 1 then return "" end
    local c = string.char(((n - 1) % 26) + (upper and 65 or 97))
    return c
  end
  local function roman(n, upper)
    local map = { { 1000, "m" }, { 900, "cm" }, { 500, "d" }, { 400, "cd" }, { 100, "c" }, { 90, "xc" },
                  { 50, "l" }, { 40, "xl" }, { 10, "x" }, { 9, "ix" }, { 5, "v" }, { 4, "iv" }, { 1, "i" } }
    local s = ""
    for _, p in ipairs(map) do
      while n >= p[1] do s = s .. p[2]; n = n - p[1] end
    end
    return upper and s:upper() or s
  end
  S.alph, S.roman = alph, roman

  local function the(name)
    local v = cnt[name] or 0
    local par = within[name]
    local own
    if name == "chapter" then own = S.appendix and alph(v, true) or tostring(v)
    elseif name == "section" and not par then own = S.appendix and alph(v, true) or tostring(v)
    elseif name == "part" then own = roman(v, true)
    else own = tostring(v) end
    if par and (name ~= "section" or true) then
      local p = the(par)
      if name == "section" and par == "chapter" then return p .. "." .. v end
      return p .. "." .. own
    end
    return own
  end
  S.the = the

  local function step(name)
    cnt[name] = (cnt[name] or 0) + 1
    for c, p in pairs(within) do
      if p == name then cnt[c] = 0 end
    end
  end
  S.step = step

  -- displayed numbers: kept as "tokens" resolved at the end (the .aux number rules)
  local numtext, numover, nnum = {}, {}, 0
  S.numtext, S.numover = numtext, numover
  local function newnum(text)
    nnum = nnum + 1
    numtext[nnum] = text
    return nnum, "\1N" .. nnum .. "\2"
  end
  S.newnum = newnum

  ----------------------------------------------------------------------
  -- stack of blocks, paragraphs, styles
  ----------------------------------------------------------------------
  local root = E("article", { class = "expx-doc", id = "expx-doc" })
  S.root = root
  local stack, par, mode, inl, runin = { root }, nil, "flow", nil, nil
  local style = {}
  S.style = function() return style end

  local function top() return stack[#stack] end
  local function end_par() if mode == "flow" then par = nil end end

  local function new_par(cls)
    local c = cls
    if style.align then c = (c and (c .. " ") or "") .. "al-" .. style.align end
    local p = E("p", c and { class = c } or nil)
    append(top(), p)
    par = p
    if runin then append(p, runin); runin = nil end
    return p
  end
  S.new_par = new_par

  local function target()
    if mode == "inline" then return inl end
    if not par then new_par() end
    return par
  end
  S.target = target

  local function add(node) return append(target(), node) end
  S.add = add

  local sizes = { tiny = 1, scriptsize = 2, footnotesize = 3, small = 4, normalsize = 5, large = 6,
                  Large = 7, LARGE = 8, huge = 9, Huge = 10 }
  local function style_attrs()
    local cls = {}
    if style.b == true then cls[#cls + 1] = "b" elseif style.b == false then cls[#cls + 1] = "nb" end
    if style.i == true then cls[#cls + 1] = "i" elseif style.i == false then cls[#cls + 1] = "up" end
    if style.sc then cls[#cls + 1] = "sc" end
    if style.tt then cls[#cls + 1] = "tt" end
    if style.sf then cls[#cls + 1] = "sf" end
    if style.u then cls[#cls + 1] = "u" end
    if style.sz and style.sz ~= 5 then cls[#cls + 1] = "sz" .. style.sz end
    local css
    if style.color then css = "color:" .. style.color end
    if #cls == 0 and not css then return nil end
    return (#cls > 0) and table.concat(cls, " ") or nil, css
  end
  local function emit_text(s)
    local cls, css = style_attrs()
    if not cls and not css then return TXT(s) end
    return E("span", { class = cls, style = css }, TXT(s))
  end
  S.emit_text = emit_text

  local function add_text(s)
    if s == "" then return end
    if mode == "flow" and not par and not s:find("%S") then return end
    add(emit_text(s))
  end
  S.add_text = add_text

  -- adds a block (div, ul, figure, ...) to the current container
  local function block(el)
    end_par()
    append(top(), el)
    return el
  end
  S.block = block

  local function push(el)
    end_par()
    append(top(), el)
    stack[#stack + 1] = el
    return el
  end
  local function pop()
    end_par()
    stack[#stack] = nil
  end
  S.push, S.pop = push, pop
  S.top = top
  S.end_par = end_par
  S.setrunin = function(el) runin = el end
  S.getrunin = function() return runin end
  S.getpar = function() return par end

  -- renders nodes inside an already existing element (own "flow" mode)
  local function with_block(el, fn)
    local ss, sp, sm, si, sr, sst = stack, par, mode, inl, runin, style
    stack = { el }; par = nil; mode = "flow"; inl = nil; runin = nil
    style = {}
    for k, v in pairs(sst) do style[k] = v end
    local ok, err = pcall(fn)
    stack, par, mode, inl, runin, style = ss, sp, sm, si, sr, sst
    if not ok then error(err, 0) end
  end
  S.with_block = with_block

  -- renders nodes as inline content inside el (no paragraphs)
  local function with_inline(el, fn)
    local sp, sm, si, sst = par, mode, inl, style
    mode = "inline"; inl = el; par = nil
    style = {}
    for k, v in pairs(sst) do style[k] = v end
    local ok, err = pcall(fn)
    par, mode, inl, style = sp, sm, si, sst
    if not ok then error(err, 0) end
  end
  S.with_inline = with_inline

  local function with_style(patch, fn)
    local saved = style
    style = {}
    for k, v in pairs(saved) do style[k] = v end
    for k, v in pairs(patch) do style[k] = v end
    fn()
    style = saved
  end
  S.with_style = with_style

  local function scoped(fn)
    local saved = style
    style = {}
    for k, v in pairs(saved) do style[k] = v end
    fn()
    style = saved
  end
  S.scoped = scoped

  ----------------------------------------------------------------------
  -- labels, \label targets and references
  ----------------------------------------------------------------------
  S.labels = {}       -- key -> {el=, numid=, kind=, name=}
  S.curtarget = nil   -- last numbered construct (target of the next \label)
  S.refs = {}         -- references to resolve at the end
  S.cites = {}
  S.anchors = 0

  local function set_target(el, numid, kind, name)
    S.curtarget = { el = el, numid = numid, kind = kind, name = name }
  end
  S.set_target = set_target

  local function register_label(key, tgt)
    tgt = tgt or S.curtarget
    local info
    if tgt and tgt.el then
      info = { el = tgt.el, numid = tgt.numid, kind = tgt.kind, name = tgt.name }
      local el = tgt.el
      if not el.a.id then el.a.id = key
      else
        local an = E("span", { id = key, class = "expx-anchor" })
        table.insert(el.c, 1, an); an.parent = el
      end
    else
      local an = E("span", { id = key, class = "expx-anchor" })
      add(an)
      info = { el = an, kind = "text" }
    end
    S.labels[key] = info
    return info
  end
  S.register_label = register_label

  local function add_ref(rmode, key, extra)
    local txt = { text = "?" }
    local a = E("a", { class = "expx-ref", href = "#" .. key, ["data-ref"] = key })
    append(a, txt)
    local rec = { mode = rmode, key = key, a = a, txt = txt, extra = extra }
    S.refs[#S.refs + 1] = rec
    add(a)
    return rec
  end
  S.add_ref = add_ref

  ----------------------------------------------------------------------
  -- lengths, colors, utilities
  ----------------------------------------------------------------------
  local function css_length(raw)
    raw = trim(raw or "")
    local num, unit = raw:match("^([%-%d%.]+)%s*(%a*)$")
    if num then
      local u = ({ pt = "pt", cm = "cm", mm = "mm", ["in"] = "in", em = "em", ex = "ex", bp = "pt",
                   pc = "pc", px = "px" })[unit]
      if u then return num .. u end
      return nil
    end
    -- 0.5\textwidth, \linewidth, 0.9\columnwidth
    local f, what = raw:match("^([%d%.]*)%s*\\(%a+)$")
    if what and (what == "textwidth" or what == "linewidth" or what == "columnwidth" or what == "hsize") then
      local k = tonumber(f ~= "" and f or "1") or 1
      return string.format("%.1f%%", k * 100)
    end
    return nil
  end
  S.css_length = css_length

  local XC = { red = "#ff0000", green = "#00ff00", blue = "#0000ff", cyan = "#00ffff", magenta = "#ff00ff",
               yellow = "#ffff00", black = "#000000", white = "#ffffff", gray = "#808080",
               darkgray = "#404040", lightgray = "#bfbfbf", brown = "#bf8040", lime = "#bfff00",
               olive = "#808000", orange = "#ff8000", pink = "#ffbfbf", purple = "#bf0040",
               teal = "#008080", violet = "#800080" }
  local function hex_to_rgb(h)
    return tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16)
  end
  local function xcolor(spec)
    spec = trim(spec or "")
    local parts = {}
    for p in (spec .. "!"):gmatch("([^!]*)!") do parts[#parts + 1] = p end
    local function base(n)
      if XC[n] then return hex_to_rgb(XC[n]) end
      return 0, 0, 0
    end
    if #parts == 1 then
      local r, g, b = base(parts[1]); return string.format("#%02x%02x%02x", r, g, b)
    end
    local r, g, b = base(parts[1])
    local i = 2
    while i <= #parts do
      local pct = tonumber(parts[i]) or 100
      local r2, g2, b2 = 255, 255, 255
      if parts[i + 1] then r2, g2, b2 = base(parts[i + 1]) end
      local a = pct / 100
      r, g, b = r * a + r2 * (1 - a), g * a + g2 * (1 - a), b * a + b2 * (1 - a)
      i = i + 2
    end
    return string.format("#%02x%02x%02x", math.floor(r + .5), math.floor(g + .5), math.floor(b + .5))
  end
  S.xcolor = xcolor

  -- plain text of a list of nodes (for attributes, tab titles, etc.)
  local function plain_text(nodes)
    local out = {}
    local function rec(ns)
      for _, n in ipairs(ns) do
        if n.t == "text" then out[#out + 1] = n.s
        elseif n.t == "group" then rec(n.c)
        elseif n.t == "math" then out[#out + 1] = n.tex
        elseif n.t == "cmd" then
          for _, a in ipairs(n.a or {}) do if type(a) == "table" then rec(a) end end
        end
      end
    end
    rec(nodes)
    return (table.concat(out):gsub("%s+", " "))
  end
  S.plain_text = plain_text

  -- renders a short LaTeX string as inline content inside el
  local function inline_string(el, s)
    with_inline(el, function() S.render(parse(s)) end)
  end
  S.inline_string = inline_string

  ----------------------------------------------------------------------
  -- math
  ----------------------------------------------------------------------
  -- splits s into parts separated by sep ("\\\\" = \\ , "&"), ignoring braces and begin/end
  local function split_top(s, sep)
    local parts, buf = {}, {}
    local depth, env = 0, 0
    local i, n = 1, #s
    local last = 1
    while i <= n do
      local c = s:sub(i, i)
      if c == "\\" then
        local nx = s:sub(i + 1, i + 1)
        if nx == "\\" and sep == "\\\\" and depth == 0 and env == 0 then
          parts[#parts + 1] = s:sub(last, i - 1)
          i = i + 2
          -- \\[2pt] and \\*
          local o = s:match("^%*?%[[^%]]*%]", i) or s:match("^%*", i)
          if o then i = i + #o end
          last = i
        elseif s:sub(i, i + 6) == "\\begin{" then
          env = env + 1; i = i + 7
        elseif s:sub(i, i + 4) == "\\end{" then
          env = env - 1; i = i + 5
        elseif nx == "" then i = i + 1
        else i = i + 2 end
      elseif c == "{" then depth = depth + 1; i = i + 1
      elseif c == "}" then depth = depth - 1; i = i + 1
      elseif c == "&" and sep == "&" and depth == 0 and env == 0 then
        parts[#parts + 1] = s:sub(last, i - 1)
        i = i + 1; last = i
      elseif c == "$" and sep == "&" then
        -- skips inline math
        local e = i + 1
        while e <= n and s:sub(e, e) ~= "$" do
          if s:sub(e, e) == "\\" then e = e + 1 end
          e = e + 1
        end
        i = e + 1
      else i = i + 1 end
    end
    parts[#parts + 1] = s:sub(last)
    return parts
  end
  S.split_top = split_top

  -- strips \label, \nonumber, \notag, \tag; returns text, labels, flags
  local function scan_row(row)
    local labels, nonum, tag = {}, false, nil
    row = row:gsub("\\label%s*(%b{})", function(g) labels[#labels + 1] = trim(g:sub(2, -2)); return "" end)
    if row:find("\\nonumber") or row:find("\\notag") then nonum = true end
    row = row:gsub("\\nonumber", ""):gsub("\\notag", "")
    row = row:gsub("\\tag(%*?)%s*(%b{})", function(star, g)
      tag = star == "*" and g:sub(2, -2) or ("(" .. g:sub(2, -2) .. ")")
      return ""
    end)
    row = row:gsub("\\qedhere", "")
    return row, labels, nonum, tag
  end

  local function strip_math(tex)
    local row, labels = scan_row(tex)
    return trim(row), labels
  end
  S.strip_math = strip_math

  local function math_span(tex, display)
    local el = E("span", { class = "expx-math", ["data-tex"] = tex,
                           ["data-display"] = display and "1" or nil })
    el.nostream = true
    local fb = E("span", { class = "expx-math-src" }, TXT(display and ("\\[" .. tex .. "\\]") or ("\\(" .. tex .. "\\)")))
    if conv.opts and conv.opts.math == "svg" and conv.mathsvg then
      local svg = conv.mathsvg(tex, display)
      if svg then
        el.a["data-svg"] = "1"
        el.a["aria-label"] = tex
        fb = E("span", { class = "expx-math-svg" }); append(fb, RAW(svg))
      end
    end
    append(el, fb)
    return el
  end
  S.math_span = math_span

  local function render_math(n)
    if not n.display then
      local tex, labels = strip_math(n.tex)
      local el = math_span(tex, false)
      add(el)
      for _, k in ipairs(labels) do register_label(k, { el = el, kind = "text" }) end
      return
    end
    S.render_display(n)
  end
  S.render_math = render_math

  local ALIGNENV = { align = true, alignat = true, flalign = true, gather = true, eqnarray = true,
                     xalignat = true, xxalignat = true }
  function S.render_display(n)
    local env = n.env or "displaymath"
    local star = n.star
    local body = n.tex
    local rows, rowinfo = {}, {}
    local blockdiv = E("div", { class = "expx-eq" })
    local numbered_env = (env == "equation" or ALIGNENV[env] or env == "multline" or env == "eqnarray")
                         and not star
    local parts
    if ALIGNENV[env] then parts = split_top(body, "\\\\") else parts = { body } end
    -- removes the empty last line (a trailing \\)
    if #parts > 1 and trim(parts[#parts]) == "" then parts[#parts] = nil end
    local firsttarget
    local texrows = {}
    for idx, row in ipairs(parts) do
      local clean, labels, nonum, tag = scan_row(row)
      if env == "eqnarray" then
        local c = split_top(clean, "&")
        if #c == 3 then clean = c[1] .. " &" .. c[2] .. " " .. c[3] end
      end
      local numid
      if tag then
        -- manual \tag: the number is what the author wrote
        local id, tok = newnum(tag)
        numid = id
        clean = clean .. " \\tag*{" .. tok .. "}"
      elseif numbered_env and not nonum and (env ~= "multline" or idx == #parts) then
        if trim(clean) ~= "" or #parts == 1 then
          step("equation")
          local id, tok = newnum(the("equation"))
          numid = id
          clean = clean .. " \\tag{" .. tok .. "}"
        end
      end
      for _, k in ipairs(labels) do
        local tgt = { el = blockdiv, numid = numid, kind = "equation" }
        if not S.labels[k] then
          if not firsttarget then firsttarget = tgt end
          register_label(k, tgt)
        end
      end
      if numid and not firsttarget then firsttarget = { el = blockdiv, numid = numid, kind = "equation" } end
      texrows[#texrows + 1] = clean
    end
    if firsttarget then S.curtarget = firsttarget end
    local tex
    local lenv = env
    if ALIGNENV[env] then
      local kind = (env == "gather") and "gather*" or ((env == "alignat" or env == "xalignat" or env == "xxalignat") and "alignat*" or "align*")
      if kind == "alignat*" then
        local ncols = body:match("^%s*{(%d+)}")
        local first = texrows[1] or ""
        first = first:gsub("^%s*{%d+}", "")
        texrows[1] = first
        tex = "\\begin{alignat*}{" .. (ncols or "2") .. "}" .. table.concat(texrows, " \\\\ ") .. "\\end{alignat*}"
      else
        tex = "\\begin{" .. kind .. "}" .. table.concat(texrows, " \\\\ ") .. "\\end{" .. kind .. "}"
      end
    elseif env == "multline" then
      -- first line left, last line right (approximation: gathered)
      local rowsm = split_top(body, "\\\\")
      local cleaned, labels = {}, {}
      for _, r in ipairs(rowsm) do local c = scan_row(r); cleaned[#cleaned + 1] = trim(c) end
      local lastnum = texrows[1] and texrows[1]:match("\\tag%*?%b{}%s*$") or ""
      tex = "\\begin{gathered}" .. table.concat(cleaned, " \\\\ ") .. "\\end{gathered}" .. lastnum
    else
      tex = texrows[1] or ""
    end
    local m = math_span(tex, true)
    block(blockdiv)
    append(blockdiv, m)
    S.afterdisplay = true
  end

  ----------------------------------------------------------------------
  -- verbatim
  ----------------------------------------------------------------------
  local function render_verb(n)
    local v = T.verbstore[n.id]
    if not v then return end
    if v.kind == "verb" then
      local c = E("code", { class = "expx-verb" }, TXT(v.body))
      add(c)
    elseif v.name == "comment" or v.name == "filecontents" or v.name == "filecontents*" then
      return
    else
      end_par()
      local pre = E("pre", { class = "expx-pre" })
      local code = E("code", nil, TXT((v.body:gsub("\n$", ""))))
      append(pre, code)
      block(pre)
    end
  end

  ----------------------------------------------------------------------
  -- commands
  ----------------------------------------------------------------------
  local CMD = {}
  S.CMD = CMD
  S.ENV = {}
  local warned_cmd = {}

  local function sub_render(nodes) S.render(nodes) end

  -- text styles
  local function textstyle(patch, toggle)
    return function(n)
      local arg = n.a[1] or {}
      local p = patch
      if toggle then p = { i = not (style.i == true) } end
      with_style(p, function() S.render(arg) end)
    end
  end
  CMD.textbf = textstyle({ b = true });  CMD.textit = textstyle({ i = true })
  CMD.textsl = textstyle({ i = true });  CMD.emph = textstyle(nil, true)
  CMD.textsc = textstyle({ sc = true }); CMD.textsf = textstyle({ sf = true })
  CMD.texttt = textstyle({ tt = true });  CMD.textrm = textstyle({ tt = false, sf = false })
  CMD.textup = textstyle({ i = false });  CMD.textmd = textstyle({ b = false })
  CMD.textnormal = textstyle({ b = false, i = false, tt = false, sf = false, sc = false })
  CMD.underline = textstyle({ u = true })
  CMD.textsmaller = textstyle({ sz = 4 })
  local function simple_el(tag, cls)
    return function(n)
      local el = E(tag, cls and { class = cls } or nil)
      add(el)
      with_inline(el, function() S.render(n.a[1] or {}) end)
    end
  end
  CMD.textsuperscript = simple_el("sup")
  CMD.textsubscript = simple_el("sub")
  CMD.mbox = simple_el("span", "nowrap")
  CMD.hbox = CMD.mbox
  CMD.fbox = simple_el("span", "fbox")
  CMD.text = CMD.mbox
  CMD.phantom = function() end; CMD.hphantom = CMD.phantom; CMD.vphantom = CMD.phantom
  CMD.MakeUppercase = simple_el("span", "upper"); CMD.uppercase = CMD.MakeUppercase
  CMD.MakeLowercase = simple_el("span", "lower"); CMD.lowercase = CMD.MakeLowercase
  CMD.makebox = function(n) S.render(n.a[1] or {}) end
  CMD.framebox = CMD.makebox
  CMD.centerline = function(n)
    end_par()
    local el = E("div", { class = "al-center" })
    block(el)
    with_inline(el, function() S.render(n.a[1] or {}) end)
  end
  CMD.parbox = function(n)
    local w = css_length(n.a[1] or "")
    local el = E("span", { class = "parbox", style = w and ("width:" .. w) or nil })
    add(el)
    with_block(el, function() S.render(n.a[2] or {}) end)
  end
  CMD.raisebox = function(n) S.render(n.a[2] or {}) end
  CMD.foreignlanguage = function(n) S.render(n.a[2] or {}) end
  CMD.texorpdfstring = function(n) S.render(n.a[1] or {}) end
  CMD.color = function(n) style.color = xcolor(n.a[1]) end
  CMD.textcolor = function(n)
    with_style({ color = xcolor(n.a[1]) }, function() S.render(n.a[2] or {}) end)
  end
  CMD.colorbox = function(n)
    local el = E("span", { class = "colorbox", style = "background:" .. xcolor(n.a[1]) })
    add(el)
    with_inline(el, function() S.render(n.a[2] or {}) end)
  end

  -- declarations (valid until the end of the group/environment)
  local DECL = {
    bfseries = { b = true }, mdseries = { b = false }, itshape = { i = true }, slshape = { i = true },
    upshape = { i = false }, scshape = { sc = true }, ttfamily = { tt = true }, sffamily = { sf = true },
    rmfamily = { tt = false, sf = false }, centering = { align = "center" },
    raggedright = { align = "left" }, raggedleft = { align = "right" },
    normalfont = { b = false, i = false, tt = false, sf = false, sc = false },
    bf = { b = true }, it = { i = true }, sl = { i = true }, tt = { tt = true }, sf = { sf = true },
    rm = { tt = false, sf = false }, sc = { sc = true }, em = "em",
  }
  for name, k in pairs(sizes) do DECL[name] = { sz = k } end
  for name, patch in pairs(DECL) do
    CMD[name] = function(n)
      if patch == "em" then style.i = not (style.i == true)
      else for k, v in pairs(patch) do style[k] = v end end
    end
  end

  -- spacing and breaks
  local function ignore() end
  for _, name in ipairs({ "noindent", "indent", "relax", "protect", "nobreak", "allowbreak", "strut",
                          "null", "ignorespaces", "unskip", "leavevmode", "smallskip", "medskip",
                          "bigskip", "clearpage", "cleardoublepage", "newpage", "pagebreak",
                          "nopagebreak", "linebreak", "nolinebreak", "hfill", "vfill", "hss",
                          "pagestyle", "thispagestyle", "pagenumbering", "setlength", "addtolength",
                          "setcounter_", "newcounter", "enlargethispage", "fontsize", "selectfont",
                          "usepackage", "bibliographystyle", "includeonly", "index", "glossary",
                          "addcontentsline", "newtheorem", "theoremstyle", "numberwithin",
                          "expxconfig", "expxtext", "expxboxlabel", "expxmarkedboxlabel", "expxreftext",
                          "expxpagemark", "expxenvname", "expxenv", "selectlanguage", "listoffigures",
                          "listoftables", "qedhere", "nocite", "hline", "toprule", "midrule",
                          "bottomrule", "cline", "normalsize_", "frenchspacing", "nonfrenchspacing",
                          "flushbottom", "raggedbottom", "sloppy", "fussy", "bigbreak", "medbreak",
                          "smallbreak", "noalign", "hyphenation", "lipsumexp", "newpage_" }) do
    CMD[name] = ignore
  end
  CMD.setcounter = function(n)
    local name, val = trim(n.a[1] or ""), tonumber(trim(n.a[2] or ""))
    if name == "secnumdepth" and val then S.secnumdepth = val
    elseif val then cnt[name] = val end
  end
  CMD.addtocounter = function(n)
    local name, val = trim(n.a[1] or ""), tonumber(trim(n.a[2] or ""))
    if val then cnt[name] = (cnt[name] or 0) + val end
  end
  CMD.stepcounter = function(n) step(trim(n.a[1] or "")) end
  CMD.refstepcounter = function(n) step(trim(n.a[1] or "")) end

  CMD.par = function() end_par() end
  CMD.newline = function() add(E("br")) end
  CMD.quad = function() add(RAW("<span class='sp' style='width:1em'></span>")) end
  CMD.qquad = function() add(RAW("<span class='sp' style='width:2em'></span>")) end
  CMD.enspace = function() add(RAW("<span class='sp' style='width:.5em'></span>")) end
  CMD.hspace = function(n)
    local w = css_length(n.a[1] or "")
    if w then add(RAW("<span class='sp' style='width:" .. w .. "'></span>")) end
  end
  CMD.vspace = function(n)
    if mode == "flow" then
      local w = css_length(n.a[1] or "")
      if w and not w:find("%%") and tonumber(w:match("^[%-%d%.]+")) and tonumber(w:match("^[%-%d%.]+")) > 0 then
        end_par()
        block(E("div", { class = "vsp", style = "height:" .. w }))
      end
    end
  end
  CMD.rule = function(n)
    local w, h = css_length(n.a[1] or ""), css_length(n.a[2] or "")
    if w and h then
      local el = E("span", { class = "expx-rule", style = "width:" .. w .. ";height:" .. h })
      add(el)
    end
  end
  CMD.today = function() add_text(D.today(S.lang)) end
  CMD.ldots = function() add_text("…") end
  CMD.item = function(n)    -- \item outside a list
    end_par()
  end

  -- footnotes
  S.footnotes = {}
  S.fnpending = nil
  local FNSYM = { "*", "†", "‡", "§", "¶", "‖", "**", "††", "‡‡" }
  local function make_footnote(n, symbol)
    local idx = #S.footnotes + 1
    local label
    if symbol then
      cnt.thanks = (cnt.thanks or 0) + 1
      label = FNSYM[cnt.thanks] or tostring(cnt.thanks)
    elseif n.o and n.o[1] then
      label = trim(n.o[1])
    else
      step("footnote")
      label = tostring(cnt.footnote)
    end
    local sup = E("sup", { class = "expx-fnref" })
    local a = E("a", { href = "#expx-fn" .. idx, id = "expx-fnref" .. idx, role = "doc-noteref",
                       ["aria-label"] = ui.footnote .. " " .. label })
    append(a, TXT(label))
    append(sup, a)
    add(sup)
    return idx, label
  end
  local function footnote_body(idx, label, nodes)
    local li = E("li", { id = "expx-fn" .. idx, class = "expx-fn", role = "doc-footnote" })
    local mark = E("span", { class = "expx-fnlabel" }, TXT(label))
    append(li, mark)
    local bodyp = E("div", { class = "expx-fnbody" })
    append(li, bodyp)
    with_block(bodyp, function() S.render(nodes) end)
    local back = E("a", { href = "#expx-fnref" .. idx, class = "expx-fnback", role = "doc-backlink",
                          ["aria-label"] = ui.back }, TXT("↩"))
    append(li, back)
    S.footnotes[idx] = li
    li.nostream = false
  end
  CMD.footnote = function(n)
    local idx, label = make_footnote(n, false)
    S.footnotes[idx] = false
    footnote_body(idx, label, n.a[1] or {})
  end
  CMD.thanks = function(n)
    local idx, label = make_footnote(n, true)
    S.footnotes[idx] = false
    footnote_body(idx, label, n.a[1] or {})
  end
  CMD.footnotemark = function(n)
    local idx, label = make_footnote(n, false)
    S.footnotes[idx] = false
    S.fnpending = { idx = idx, label = label }
  end
  CMD.footnotetext = function(n)
    local p = S.fnpending
    if p then
      footnote_body(p.idx, p.label, n.a[1] or {})
      S.fnpending = nil
    end
  end

  -- references
  CMD.label = function(n) register_label(n.a[1]) end
  CMD.ref = function(n) add_ref("ref", n.a[1]) end
  CMD.eqref = function(n) add_ref("eqref", n.a[1]) end
  CMD.pageref = function(n) add_ref("pageref", n.a[1]) end
  CMD.nameref = function(n) add_ref("nameref", n.a[1]) end
  CMD.vref = CMD.ref
  CMD.autoref = function(n) add_ref("autoref", n.a[1]) end
  CMD.cref = function(n)
    local keys = {}
    for k in (n.a[1] or ""):gmatch("[^,]+") do keys[#keys + 1] = trim(k) end
    for i, k in ipairs(keys) do
      if i > 1 then add_text(i == #keys and (" " .. (S.lang == "es" and "y" or S.lang == "fr" and "et" or S.lang == "de" and "und" or S.lang == "it" and "e" or S.lang == "pt" and "e" or "and") .. " ") or ", ") end
      add_ref("autoref", k, { lower = true, notype = i > 1 })
    end
  end
  CMD.Cref = function(n) add_ref("autoref", (n.a[1] or ""):match("[^,]+") or "") end
  CMD.expxref = function(n)
    local key = n.a[1]
    local rec = add_ref("ref", key)
    rec.a.a.class = "expx-ref expx-xref"
    rec.a.a["data-page"] = conv.labelpage(key)
    local tpl = conv.texts and conv.texts.ref
    if tpl then
      local note = E("span", { class = "expx-xnote", hidden = true })
      note.nostream = true
      add(note)
      S.xnotes = S.xnotes or {}
      S.xnotes[#S.xnotes + 1] = { el = note, key = key }
    end
  end

  if conv.refalias then CMD[conv.refalias] = CMD.expxref end

  local function cite_command(kind)
    return function(n)
      local pre, post, keys = n.o[1], n.o[2], n.a[1] or ""
      local list = {}
      for k in keys:gmatch("[^,]+") do list[#list + 1] = trim(k) end
      local wrap = kind
      local sp = E("span", { class = "expx-cite" })
      add(sp)
      with_inline(sp, function()
        if wrap == "t" or wrap == "author" or wrap == "year" or wrap == "alp" then
          -- without brackets
        elseif wrap == "p" then add_text("(")
        else add_text("[") end
        if pre then add_text(plain_text(parse(pre)) .. " ") end
        for i, k in ipairs(list) do
          if i > 1 then add_text(wrap == "p" and "; " or ", ") end
          local txt = { text = "?" }
          local a = E("a", { href = "#bib-" .. k, class = "expx-ref", ["data-bib"] = k })
          append(a, txt)
          S.cites[#S.cites + 1] = { key = k, a = a, txt = txt, mode = kind }
          add(a)
        end
        if post then add_text(", " .. plain_text(parse(post))) end
        if wrap == "t" or wrap == "author" or wrap == "year" or wrap == "alp" then
        elseif wrap == "p" then add_text(")")
        else add_text("]") end
      end)
    end
  end
  CMD.cite = cite_command("c"); CMD.citep = cite_command("p"); CMD.citet = cite_command("t")
  CMD.parencite = cite_command("p"); CMD.textcite = cite_command("t")
  CMD.citealp = cite_command("alp"); CMD.citeauthor = cite_command("author"); CMD.citeyear = cite_command("year")

  local function safe_url(u)
    u = trim(u)
    if u:lower():match("^javascript:") or u:lower():match("^data:") or u:lower():match("^vbscript:") then return "#" end
    return u
  end
  CMD.url = function(n)
    local u = safe_url(n.a[1] or "")
    local a = E("a", { href = u, class = "expx-url" }, TXT(n.a[1] or ""))
    a.nostream = false
    add(a)
  end
  CMD.href = function(n)
    local a = E("a", { href = safe_url(n.a[1] or ""), class = "expx-url" })
    add(a)
    with_inline(a, function() S.render(n.a[2] or {}) end)
  end
  CMD.hyperref = function(n)
    local key = n.o[1]
    if key then
      local a = E("a", { href = "#" .. key, class = "expx-ref", ["data-ref"] = key })
      add(a)
      with_inline(a, function() S.render(n.a[1] or {}) end)
    else
      S.render(n.a[1] or {})
    end
  end
  CMD.hypertarget = function(n) S.render(n.a[2] or {}) end

  -- title, author, date
  S.meta = { title = conv.title, author = conv.author, date = conv.date }
  CMD.title = function(n) S.meta.title = n.a[1] end
  CMD.author = function(n) S.meta.author = n.a[1] end
  CMD.date = function(n) S.meta.date = n.a[1] or {} end

  -- lipsum
  CMD.lipsum = function(n)
    local spec = n.o[1] or "1-7"
    local a, b = spec:match("^%s*(%d+)%s*%-%s*(%d+)%s*$")
    if not a then a = spec:match("^%s*(%d+)%s*$"); b = a end
    a, b = tonumber(a) or 1, tonumber(b) or 7
    local paras = conv.lipsum and conv.lipsum() or {}
    for k = a, b do
      local text = paras[k]
      if text then
        end_par()
        add_text((text:gsub("%s+", " ")))
        end_par()
      end
    end
  end

  -- images
  CMD.includegraphics = function(n)
    local name = trim(n.a[1] or "")
    local opt = n.o[1] or ""
    local width, height
    local w = opt:match("width%s*=%s*([^,]+)")
    local h = opt:match("height%s*=%s*([^,]+)")
    local sc = opt:match("scale%s*=%s*([%d%.]+)")
    width = w and css_length(trim(w))
    height = h and css_length(trim(h))
    local el = S.make_graphic(name, width, height, sc)
    add(el)
  end
  function S.make_graphic(name, width, height, scale)
    local src, kind = conv.graphic(name)
    if src then
      local style_s = {}
      if width then style_s[#style_s + 1] = "width:" .. width end
      if height then style_s[#style_s + 1] = "height:" .. height end
      if scale and not width then style_s[#style_s + 1] = "width:" .. string.format("%.0f%%", tonumber(scale) * 100) end
      if kind == "svg-inline" then
        local el = E("span", { class = "expx-svg", role = "img", ["aria-label"] = name,
                               style = (#style_s > 0) and table.concat(style_s, ";") or nil })
        el.nostream = true
        append(el, RAW(src))
        return el
      end
      local img = E("img", { src = src, alt = name, class = "expx-img", loading = "lazy",
                             style = (#style_s > 0) and table.concat(style_s, ";") or nil })
      return img
    end
    local ph = E("span", { class = "expx-missing", role = "img", ["aria-label"] = name },
                 TXT("[" .. ui.figure_alt .. ": " .. name .. "]"))
    ph.nostream = true
    return ph
  end

  CMD.maketitle = function() S.maketitle() end
  CMD.tableofcontents = function()
    end_par()
    local nav = E("nav", { class = "expx-toc-inline", ["aria-label"] = ui.toc })
    nav.nostream = true
    block(nav)
    S.toc_place = nav
  end
  CMD.appendix = function()
    S.appendix = true
    if S.hasChapter then cnt.chapter = 0 else cnt.section = 0 end
    cnt.subsection = 0
  end
  CMD.bibliography = function(n) S.bibliography(n.a[1] or "") end

  CMD.multicolumn = function(n) S.render(n.a[3] or {}) end
  CMD.multirow = function(n) S.render(n.a[3] or {}) end
  CMD.caption = function(n) S.caption(n) end
  CMD.captionof = function(n) S.caption({ a = { nil, n.a[2] }, o = {}, star = false }, n.a[1]) end
  CMD.bibitem = function(n) end

  ----------------------------------------------------------------------
  -- sections
  ----------------------------------------------------------------------
  local LEVEL = { part = -1, chapter = 0, section = 1, subsection = 2, subsubsection = 3, paragraph = 4,
                  subparagraph = 5 }
  S.headings = {}
  local nhead = 0
  S.autolevels = conv.autolevels or {}      -- [1..4] = true  (chapter=1 ... subsubsection=4)
  S.autostack = {}
  local AUTOLVL = { chapter = 1, section = 2, subsection = 3, subsubsection = 4 }

  function S.autobox_close_to(lvl)
    while #S.autostack > 0 and S.autostack[#S.autostack] >= lvl do
      S.autostack[#S.autostack] = nil
      S.close_box()
    end
  end

  local function section_cmd(name)
    return function(n)
      local lvl = LEVEL[name]
      local al = AUTOLVL[name]
      if al and S.autolevels[al] then
        S.autobox_close_to(al)
        S.open_box(nil, true)
        S.autostack[#S.autostack + 1] = al
      end
      end_par()
      local numbered = (not n.star) and lvl <= S.secnumdepth
      local numid, numtok
      if numbered then
        step(name)
        numid, numtok = newnum(the(name))
      end
      local titlenodes = n.a[1] or {}
      if lvl >= 4 then
        -- paragraph and subparagraph: title on the same line as the text
        local head = E("strong", { class = "expx-runin" })
        with_inline(head, function() S.render(titlenodes) end)
        head.c[#head.c + 1] = TXT(" ")
        runin = head
        return
      end
      local hl = lvl + (S.hasChapter and 2 or 2)
      if not S.hasChapter then hl = lvl + 1 end
      if lvl == -1 then hl = 2 end
      if hl < 2 then hl = 2 end
      if hl > 6 then hl = 6 end
      nhead = nhead + 1
      local h = E("h" .. hl, { class = "expx-sec expx-" .. name, id = "expx-h" .. nhead })
      if numbered then
        local nspan = E("span", { class = "expx-secnum" }, TXT(numtok))
        append(h, nspan); append(h, TXT(" "))
      end
      local tspan = E("span", { class = "expx-sectitle" })
      append(h, tspan)
      with_inline(tspan, function() S.render(titlenodes) end)
      block(h)
      if numbered then set_target(h, numid, "section", name) else S.curtarget = { el = h, kind = "section" } end
      S.headings[#S.headings + 1] = { level = lvl, id = h.a.id, numtok = numtok, title = titlenodes, el = h,
                                      numbered = numbered, hl = hl }
      h.heading = S.headings[#S.headings]
    end
  end
  for name in pairs(LEVEL) do CMD[name] = section_cmd(name) end

  ----------------------------------------------------------------------
  -- main loop
  ----------------------------------------------------------------------
  local function warn_unknown_cmd(name)
    if not warned_cmd[name] then
      warned_cmd[name] = true
      warn("cmd:" .. name, "command \\" .. name .. " is not supported in HTML (ignored)")
    end
  end

  function S.render(nodes)
    for _, n in ipairs(nodes) do
      local t = n.t
      if t == "text" then
        if S.afterdisplay and mode == "flow" and n.s:find("%S") then
          S.afterdisplay = false
          new_par("cont")
        end
        add_text(n.s)
      elseif t == "par" then end_par()
      elseif t == "group" then
        scoped(function() S.render(n.c) end)
      elseif t == "math" then render_math(n)
      elseif t == "br" then
        if mode == "flow" and not par then
          -- loose \\ between blocks: ignore
        else add(E("br")) end
      elseif t == "amp" then add_text("&")
      elseif t == "verb" then render_verb(n)
      elseif t == "env" then S.render_env(n)
      elseif t == "cmd" then
        local f = CMD[n.n]
        if f then f(n)
        else
          local sp = T.SPECIAL[n.n]
          if sp then add_text(sp)
          else warn_unknown_cmd(n.n) end
        end
      end
    end
  end

  function S.render_env(n)
    local h = S.ENV[n.n]
    if h then return h(n) end
    -- math environments outside $..$
    if T.MATHENV[n.n:gsub("%*$", "")] then
      local base = n.n:gsub("%*$", "")
      return S.render_display({ t = "math", display = true, env = base, star = n.n:find("%*$") ~= nil, tex = n.body })
    end
    if conv.envdefs and conv.envdefs[n.n] then
      return S.render(parse(n.body))
    end
    if T.RAWENV[n.n] and conv.rawsvg then
      local svg = conv.rawsvg(n.n, n.raw or ("\\begin{" .. n.n .. "}" .. (n.opt and ("[" .. n.opt .. "]") or "") .. n.body .. "\\end{" .. n.n .. "}"))
      local el
      if svg then
        el = E("span", { class = "expx-svg expx-svg-fig", role = "img", ["aria-label"] = n.n })
        append(el, RAW(svg))
      else
        warn("raw:" .. n.n, "'" .. n.n .. "' needs latex+dvisvgm (or pdflatex+pdftocairo) to become SVG; showing a placeholder")
        el = E("span", { class = "expx-missing", role = "img" }, TXT("[" .. n.n .. "]"))
      end
      el.nostream = true
      S.add(el)
      return
    end
    if not warned_cmd["env:" .. n.n] then
      warned_cmd["env:" .. n.n] = true
      warn("env:" .. n.n, "environment '" .. n.n .. "' is not supported in HTML; its content is shown as plain text")
    end
    local div = E("div", { class = "expx-env expx-env-" .. n.n:gsub("[^%w%-]", "") })
    push(div)
    scoped(function() S.render(parse(n.body)) end)
    pop()
  end

  -- loads environments (lists, theorems, tables, floats, boxes)
  S.envmodule = dofile(conv.dir .. "expandtex-html-env.lua")
  S.envmodule(S, conv, T, D)

  ----------------------------------------------------------------------
  -- title
  ----------------------------------------------------------------------
  function S.maketitle()
    end_par()
    local hd = E("header", { class = "expx-title" })
    block(hd)
    local function part(cls, nodes, tag)
      if not nodes then return end
      local el = E(tag or "div", { class = cls })
      append(hd, el)
      with_inline(el, function() S.render(nodes) end)
      return el
    end
    local m = S.meta
    if m.title then local h1 = part("expx-doctitle", m.title, "h1"); S.doctitle = h1 end
    if m.author then
      -- \and separates authors
      local authors, cur = {}, {}
      for _, nd in ipairs(m.author) do
        if nd.t == "cmd" and nd.n == "and" then authors[#authors + 1] = cur; cur = {}
        else cur[#cur + 1] = nd end
      end
      authors[#authors + 1] = cur
      local box = E("div", { class = "expx-authors" })
      append(hd, box)
      for _, a in ipairs(authors) do
        local el = E("div", { class = "expx-author" })
        append(box, el)
        with_inline(el, function() S.render(a) end)
      end
    end
    local date = m.date
    if date == nil then
      local el = E("div", { class = "expx-date" }, TXT(D.today(S.lang)))
      append(hd, el)
    elseif #date > 0 then
      part("expx-date", date)
    end
    S.maketitle_done = true
  end
  CMD["and"] = function() add_text(" ") end

  return S
end
