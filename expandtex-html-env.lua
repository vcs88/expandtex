-- expandtex-html-env.lua
-- ExpandTeX 0.5.0 -- LaTeX -> HTML converter, part 2: environments.
-- boxes (expbox), expandable sections (exptype), theorems and proofs, lists,
-- tables, figures and floating tables, bibliography, reference resolution.

return function(S, conv, T, D)
  local E, TXT, RAW, append = D.E, D.T, D.RAW, D.append
  local parse, trim, warn = T.parse, T.trim, T.warn
  local ui = S.ui
  local ENV = S.ENV
  local CMD = S.CMD
  local add, add_text, push, pop, block = S.add, S.add_text, S.push, S.pop, S.block
  local with_inline, with_block, scoped, with_style = S.with_inline, S.with_block, S.scoped, S.with_style
  local newnum, the, step = S.newnum, S.the, S.step
  local expx = conv.expx or { details = {}, boxes = {}, labels = {} }
  local expxp = conv.expxp or { S = {}, X = {}, N = {}, F = 10 }

  ----------------------------------------------------------------------
  -- texts (templates exported by TeX)
  ----------------------------------------------------------------------
  local function fmt_range(a, b)
    if not a or not b then return "?" end
    if a == b then return tostring(a) end
    return a .. "–" .. b
  end
  S.fmt_range = fmt_range

  -- replaces #1 #2 #3 in the texts of el by values (a string or an element whose children are inserted)
  local function subst(el, vals)
    local i = 1
    while i <= #el.c do
      local ch = el.c[i]
      if ch.text then
        local a, b, d = ch.text:find("#(%d)")
        if a then
          local before, after = ch.text:sub(1, a - 1), ch.text:sub(b + 1)
          local repl = vals[tonumber(d)]
          local new = {}
          if before ~= "" then new[#new + 1] = TXT(before) end
          if type(repl) == "table" then
            for _, cn in ipairs(repl.c) do new[#new + 1] = cn end
          elseif repl ~= nil then new[#new + 1] = TXT(tostring(repl)) end
          local after_n
          if after ~= "" then new[#new + 1] = TXT(after); after_n = #new end
          table.remove(el.c, i)
          for k, nn in ipairs(new) do table.insert(el.c, i + k - 1, nn); nn.parent = el end
          i = after_n and (i + after_n - 1) or (i + #new)
        else i = i + 1 end
      elseif ch.c then subst(ch, vals); i = i + 1
      else i = i + 1 end
    end
  end

  -- renders the template (LaTeX text with #1 #2 #3) inside el
  local function render_template(el, tpl, vals)
    with_inline(el, function() S.render(parse(tpl)) end)
    subst(el, vals)
  end
  S.render_template = render_template

  local function title_el(titleraw)
    local sp = E("span", { class = "expx-ttl" })
    with_inline(sp, function() S.render(parse(titleraw)) end)
    return sp
  end

  ----------------------------------------------------------------------
  -- boxes
  ----------------------------------------------------------------------
  S.nbox, S.ndet = 0, 0
  S.boxstack = {}
  local function rgbcss(s)
    local r, g, b = s:match("([%d%.]+),([%d%.]+),([%d%.]+)")
    return string.format("rgb(%d,%d,%d)", math.floor((tonumber(r) or 0) * 255 + .5),
      math.floor((tonumber(g) or 0) * 255 + .5), math.floor((tonumber(b) or 0) * 255 + .5))
  end
  local fsize = tonumber(expxp.F) or 10
  local function em(v) return string.format("%.3fem", (tonumber(v) or 0) / fsize) end

  function S.open_box(opts, auto)
    S.nbox = S.nbox + 1
    local id = S.nbox
    local info = expx.boxes[id] or {}
    local st = expxp.S[id]
    local box = E("section", { class = "expx-box", id = "expx-b" .. id, ["data-box"] = id,
                               ["data-start"] = info.a, ["data-end"] = info.b,
                               ["data-parent"] = info.parent or 0 })
    local hidden = (st == "hidden")
    if hidden then
      box.a.class = "expx-box expx-box-plain"
    elseif st then
      local lw = tonumber(st.lw) or 1
      local lm, rm = tonumber(st.lm) or 0, tonumber(st.rm) or 0
      local css = {
        "--bx-bd:" .. rgbcss(st.color or "0,0,0"), "--bx-bg:" .. rgbcss(st.fill or "1,1,1"),
        "--bx-bw:" .. em(st.rule), "--bx-pt:" .. em(st.pt), "--bx-pr:" .. em(st.pr),
        "--bx-pb:" .. em(st.pb), "--bx-pl:" .. em(st.pl),
        "--bx-bs:" .. ((st.border == "0") and "none" or ((st.dashed == "1") and "dashed" or "solid")),
      }
      if lw > 0 then
        css[#css + 1] = string.format("margin-left:%.2f%%", lm / lw * 100)
        css[#css + 1] = string.format("margin-right:%.2f%%", rm / lw * 100)
      end
      box.a.style = table.concat(css, ";")
    end
    if not hidden then
      local head = E("div", { class = "expx-boxhead" })
      head.nostream = true
      local lbl = E("span", { class = "expx-boxlabel", ["aria-live"] = "off" })
      if info.a then
        local word = (info.a == info.b) and ui.page or ui.pages
        append(lbl, TXT(word .. " " .. fmt_range(info.a, info.b)))
      end
      append(head, lbl)
      append(box, head)
    end
    push(box)
    S.boxstack[#S.boxstack + 1] = box
    return box
  end

  function S.close_box()
    local box = S.boxstack[#S.boxstack]
    S.boxstack[#S.boxstack] = nil
    -- closes everything left open inside the box
    while S.top() ~= box and S.top() ~= S.root do pop() end
    if S.top() == box then pop() end
  end

  ENV.expbox = function(n)
    S.open_box(n.opt, false)
    scoped(function() S.render(parse(n.body)) end)
    S.close_box()
  end

  ----------------------------------------------------------------------
  -- expandable environments: [ {Title}, exptype, state=open ]
  ----------------------------------------------------------------------
  local expandable = {}
  for _, name in ipairs(conv.expandable or {}) do expandable[name] = true end

  local function parse_exp_opt(raw)
    local r = { exptype = false, title = nil, state = nil, rest = {} }
    if not raw then return r end
    local items, depth, buf = {}, 0, {}
    for i = 1, #raw do
      local c = raw:sub(i, i)
      if c == "{" then depth = depth + 1 elseif c == "}" then depth = depth - 1 end
      if c == "," and depth == 0 then items[#items + 1] = table.concat(buf); buf = {}
      else buf[#buf + 1] = c end
    end
    items[#items + 1] = table.concat(buf)
    for _, it in ipairs(items) do
      it = trim(it)
      if it:sub(1, 1) == "{" and it:sub(-1) == "}" then r.title = it:sub(2, -2)
      elseif it == "exptype" then r.exptype = true
      elseif it:match("^exptype%s*=") then r.exptype = true
      elseif it:match("^state%s*=") then r.state = trim(it:match("=(.*)$"))
      elseif it ~= "" then r.rest[#r.rest + 1] = it end
    end
    return r
  end

  local function detail_summary(sum, r, env, info)
    local range = fmt_range(info.s, info.e)
    local single = (info.s == info.e)
    local n = (info.s and info.e) and (info.e - info.s + 1) or "?"
    local texts = conv.texts or {}
    local tpl
    local titleel
    if r.title and trim(r.title) ~= "" then titleel = title_el(r.title)
    else
      local nm = (conv.envnames or {})[env]
      if nm then titleel = title_el(nm) end
    end
    local lbl = E("span", { class = "expx-dlabel" })
    if titleel then
      tpl = single and (texts.detlabel1 or texts.detlabel) or texts.detlabel
      render_template(lbl, tpl or "#1: #2 (#3)", { titleel, range, tostring(n) })
    else
      tpl = single and (texts.boxlabel1 or texts.boxlabel) or texts.boxlabel
      render_template(lbl, tpl or "#1 (#2)", { range, tostring(n), "" })
    end
    append(sum, lbl)
    -- visual marker (arrow) and state hint
    sum.nostream = true
  end

  local function make_detail(n, r, inner)
    S.ndet = S.ndet + 1
    local id = S.ndet
    local info = expx.details[id]
    if not info then
      warn("detail-data", "no page data for the expandable section #" .. id ..
        " (recompile with output=expanded, then run the converter again)")
      info = { s = nil, e = nil, open = false, parent = 0, box = 0 }
    end
    local open = info.open
    if r.state == "open" then open = true end
    local det = E("details", { class = "expx-detail", id = "expx-d" .. id, ["data-detail"] = id,
                               ["data-start"] = info.s, ["data-end"] = info.e,
                               ["data-parent"] = info.parent or 0, ["data-box"] = info.box or 0,
                               ["data-env"] = n.n, open = open and true or nil })
    local sum = E("summary", { class = "expx-summary" })
    append(det, sum)
    detail_summary(sum, r, n.n, info)
    local body = E("div", { class = "expx-dbody" })
    push(det)
    push(body)
    inner()
    pop()
    pop()
    return det
  end

  ----------------------------------------------------------------------
  -- theorems and proofs
  ----------------------------------------------------------------------
  S.theorem_cnt = {}
  local function theorem_head(def, numtok, note_el, headclass)
    local head = E("span", { class = "expx-thm-head " .. (headclass or "") })
    local nm = E("span", { class = "expx-thm-name" })
    with_inline(nm, function() S.render(parse(def.title)) end)
    append(head, nm)
    if numtok then
      append(head, TXT(" "))
      append(head, E("span", { class = "expx-thm-num" }, TXT(numtok)))
    end
    if note_el then
      append(head, TXT(" ("))
      append(head, note_el)
      append(head, TXT(")"))
    end
    append(head, TXT(". "))
    return head
  end

  local function qed_mark()
    local sym = (conv.defs or {}).qedsymbol
    local el = E("span", { class = "expx-qed", ["aria-hidden"] = "true" }, TXT("□"))
    return el
  end

  local function render_theorem(n, def, titleraw)
    local div = E("div", { class = "expx-thm expx-thm-" .. (def.style or "plain"), ["data-env"] = n.n })
    local numid, numtok
    if not def.star then
      local c = def.counter
      step(c)
      numid, numtok = newnum(the(c))
    end
    local note
    if titleraw and trim(titleraw) ~= "" then note = title_el(titleraw) end
    push(div)
    S.set_target(div, numid, "theorem", def.title)
    S.setrunin(theorem_head(def, numtok, note))
    scoped(function()
      if (def.style or "plain") == "plain" then S.style().i = true end
      S.render(parse(n.body))
    end)
    -- if nobody consumed the head (empty body), emit it on its own
    if S.getrunin() then
      local p = S.new_par()
    end
    pop()
    return div
  end

  local function render_proof(n, titleraw)
    local div = E("div", { class = "expx-proof", ["data-env"] = n.n })
    local pname = (conv.defs or {}).proofname
    local head = E("span", { class = "expx-thm-head expx-proof-head" })
    local nm = E("span", { class = "expx-thm-name" })
    if titleraw and trim(titleraw) ~= "" then
      with_inline(nm, function() S.render(parse(titleraw)) end)
    elseif pname then
      with_inline(nm, function() S.render(parse(pname.body)) end)
    else
      append(nm, TXT(ui.proof))
    end
    append(head, nm); append(head, TXT(". "))
    push(div)
    S.setrunin(head)
    scoped(function() S.render(parse(n.body)) end)
    if S.getrunin() then S.new_par() end
    -- end-of-proof mark
    local p = S.getpar()
    local q = qed_mark()
    if p then append(p, q)
    else
      local last = div.c[#div.c]
      if last and last.tag == "p" then append(last, q)
      else append(div, E("p", { class = "expx-qedline" }, q)) end
    end
    pop()
    return div
  end

  -- handles an environment that may be expandable
  local function theoremlike(n)
    local def = S.theorems[n.n]
    local isproof = (n.n == "proof") and not def
    if not def and not isproof then return false end
    local r
    local titleraw = n.opt
    if expandable[n.n] then
      r = parse_exp_opt(n.opt)
      if r.exptype then
        for _, bad in ipairs(r.rest) do
          warn("optbad:" .. bad, "option '" .. bad .. "' in environment " .. n.n .. " (titles must be in braces: [{Title}, exptype])")
        end
        titleraw = r.title
        local function inner()
          if isproof then render_proof(n, titleraw) else render_theorem(n, def, titleraw) end
        end
        make_detail(n, r, inner)
        return true
      end
    end
    if isproof then render_proof(n, titleraw) else render_theorem(n, def, titleraw) end
    return true
  end

  -- registers the environments: any theorem, proof and expandable environment
  local function register_env(name)
    ENV[name] = function(n)
      if theoremlike(n) then return end
      -- expandable environment that is not a theorem (e.g. a user environment)
      local r = parse_exp_opt(n.opt)
      if expandable[n.n] and r.exptype then
        make_detail(n, r, function()
          local div = E("div", { class = "expx-env expx-env-user", ["data-env"] = n.n })
          push(div)
          scoped(function() S.render(parse(n.body)) end)
          pop()
        end)
        return
      end
      local div = E("div", { class = "expx-env expx-env-user" })
      push(div)
      scoped(function() S.render(parse(n.body)) end)
      pop()
    end
  end
  for name in pairs(S.theorems) do register_env(name) end
  for name in pairs(expandable) do if not ENV[name] then register_env(name) end end
  register_env("proof")

  ----------------------------------------------------------------------
  -- simple environments
  ----------------------------------------------------------------------
  local function simple_div(cls, patch, tag)
    return function(n)
      local el = E(tag or "div", { class = cls })
      push(el)
      scoped(function()
        if patch then for k, v in pairs(patch) do S.style()[k] = v end end
        S.render(parse(n.body))
      end)
      pop()
    end
  end
  ENV.center = simple_div("expx-center", { align = "center" })
  ENV.flushleft = simple_div("expx-flushleft", { align = "left" })
  ENV.flushright = simple_div("expx-flushright", { align = "right" })
  ENV.quote = simple_div("expx-quote", nil, "blockquote")
  ENV.quotation = ENV.quote
  ENV.titlepage = simple_div("expx-titlepage")
  ENV.multicols = simple_div("expx-multicols")
  ENV.spacing = simple_div("expx-spacing")
  ENV.verse = function(n)
    local el = E("div", { class = "expx-verse" })
    push(el)
    local lines = {}
    for ln in (n.body .. "\\\\"):gmatch("(.-)\\\\") do lines[#lines + 1] = ln end
    for _, ln in ipairs(lines) do
      if trim(ln) ~= "" then
        local p = E("p")
        append(el, p)
        with_inline(p, function() S.render(parse(ln)) end)
      end
    end
    pop()
  end
  for name, sz in pairs({ tiny = 1, scriptsize = 2, footnotesize = 3, small = 4, large = 6, Large = 7,
                          LARGE = 8, huge = 9, Huge = 10 }) do
    ENV[name] = function(n)
      scoped(function() S.style().sz = sz; S.render(parse(n.body)) end)
    end
  end
  ENV.minipage = function(n)
    local w = S.css_length(n.args[1] or "")
    local el = E("div", { class = "expx-minipage", style = w and ("width:" .. w) or nil })
    push(el)
    scoped(function() S.render(parse(n.body)) end)
    pop()
  end
  ENV.abstract = function(n)
    local sec = E("section", { class = "expx-abstract" })
    local an = (conv.defs or {}).abstractname
    local h = E("h2", { class = "expx-abstract-title" })
    if an then with_inline(h, function() S.render(parse(an.body)) end) else append(h, TXT(ui.abstract)) end
    append(sec, h)
    push(sec)
    scoped(function() S.render(parse(n.body)) end)
    pop()
  end
  ENV["document"] = function(n) S.render(parse(n.body)) end

  ----------------------------------------------------------------------
  -- lists
  ----------------------------------------------------------------------
  local function split_items(nodes)
    local items, pre = {}, {}
    local cur
    for _, nd in ipairs(nodes) do
      if nd.t == "cmd" and nd.n == "item" then
        cur = { opt = nd.o and nd.o[1] or nil, nodes = {} }
        items[#items + 1] = cur
      elseif cur then cur.nodes[#cur.nodes + 1] = nd
      else pre[#pre + 1] = nd end
    end
    return items, pre
  end

  local enumdepth, itemdepth = 0, 0
  local ENUMSTYLE = { function(n) return n .. "." end,
                      function(n) return "(" .. S.alph(n) .. ")" end,
                      function(n) return S.roman(n) .. "." end,
                      function(n) return S.alph(n, true) .. "." end }
  local ITEMSYM = { "•", "–", "∗", "·" }

  local function label_from_pattern(pat, n)
    local s = pat
    s = s:gsub("\\arabic%*", tostring(n)):gsub("\\alph%*", S.alph(n)):gsub("\\Alph%*", S.alph(n, true))
    s = s:gsub("\\roman%*", S.roman(n)):gsub("\\Roman%*", S.roman(n, true))
    s = s:gsub("\\textbullet", "•"):gsub("\\textasteriskcentered", "∗"):gsub("\\bullet", "•")
    s = s:gsub("\\%-", "–"):gsub("\\textendash", "–")
    return (s:gsub("[{}]", ""))
  end
  local function pattern_from_short(opt)   -- "(a)" "1." "i)" "A."
    local o = trim(opt)
    if o:find("=") then return nil end
    local pat = o:gsub("%f[%w]1%f[%W]", "\\arabic*"):gsub("%f[%w]a%f[%W]", "\\alph*")
    pat = pat:gsub("%f[%w]A%f[%W]", "\\Alph*"):gsub("%f[%w]i%f[%W]", "\\roman*"):gsub("%f[%w]I%f[%W]", "\\Roman*")
    if pat == o then return nil end
    return pat
  end

  local function list_env(kind)
    return function(n)
      local nodes = parse(n.body)
      local items, pre = split_items(nodes)
      local pattern
      if n.opt then
        pattern = n.opt:match("label%s*=%s*([^,%]]+)")
        if pattern then pattern = trim(pattern) else pattern = pattern_from_short(n.opt) end
      end
      local level
      if kind == "enumerate" then enumdepth = enumdepth + 1; level = enumdepth
      elseif kind == "itemize" then itemdepth = itemdepth + 1; level = itemdepth end
      local lst = E((kind == "description") and "dl" or "ul", { class = "expx-list expx-" .. kind })
      push(lst)
      if #pre > 0 then S.render(pre) end
      local count = 0
      for _, it in ipairs(items) do
        local li, body
        if kind == "description" then
          local dt = E("dt")
          append(lst, dt)
          if it.opt then with_inline(dt, function() with_style({ b = true }, function() S.render(parse(it.opt)) end) end) end
          li = E("dd")
          append(lst, li)
          body = li
        else
          count = count + 1
          li = E("li", { class = "expx-item" })
          append(lst, li)
          local lbl
          if kind == "enumerate" then
            local text
            if it.opt then text = nil
            elseif pattern then text = label_from_pattern(pattern, count)
            else text = (ENUMSTYLE[math.min(level, 4)])(count) end
            lbl = E("span", { class = "expx-lbl" })
            if it.opt then with_inline(lbl, function() S.render(parse(it.opt)) end)
            else
              local id, tok = newnum(text)
              append(lbl, TXT(tok))
              S.set_target(li, id, "item")
            end
          else
            lbl = E("span", { class = "expx-lbl" })
            if it.opt then with_inline(lbl, function() S.render(parse(it.opt)) end)
            else append(lbl, TXT(pattern and label_from_pattern(pattern, count) or ITEMSYM[math.min(level, 4)])) end
            S.set_target(li, nil, "item")
          end
          append(li, lbl)
          body = E("div", { class = "expx-li-body" })
          append(li, body)
        end
        local saved_stack_top = li
        with_block(body, function() S.render(it.nodes) end)
        -- removes an empty paragraph
        for k = #body.c, 1, -1 do
          local ch = body.c[k]
          if ch.tag == "p" and #ch.c == 0 then table.remove(body.c, k) end
        end
      end
      pop()
      if kind == "enumerate" then enumdepth = enumdepth - 1
      elseif kind == "itemize" then itemdepth = itemdepth - 1 end
    end
  end
  ENV.itemize = list_env("itemize")
  ENV.enumerate = list_env("enumerate")
  ENV.description = list_env("description")
  ENV.compactitem = ENV.itemize; ENV.compactenum = ENV.enumerate

  ----------------------------------------------------------------------
  -- tables (tabular)
  ----------------------------------------------------------------------
  local function parse_colspec(spec)
    local cols = {}
    local i, pendingleft = 1, false
    local n = #spec
    local function expand_star(s)
      return (s:gsub("%*%s*(%b{})%s*(%b{})", function(cnt, body)
        local k = tonumber(cnt:sub(2, -2)) or 1
        return string.rep(body:sub(2, -2), k)
      end))
    end
    spec = expand_star(spec)
    n = #spec
    while i <= n do
      local c = spec:sub(i, i)
      if c == "|" then
        if #cols == 0 then pendingleft = true else cols[#cols].br = true end
      elseif c == "l" or c == "c" or c == "r" then
        cols[#cols + 1] = { a = c, bl = pendingleft }; pendingleft = false
      elseif c == "p" or c == "m" or c == "b" or c == "X" or c == "S" then
        local w
        if spec:sub(i + 1, i + 1) == "{" then
          local e = T.match_brace(spec, i + 1)
          if e then w = spec:sub(i + 2, e - 1); i = e end
        end
        cols[#cols + 1] = { a = (c == "S") and "r" or "l", w = w, bl = pendingleft }; pendingleft = false
      elseif c == "@" or c == "!" or c == ">" or c == "<" then
        if spec:sub(i + 1, i + 1) == "{" then
          local e = T.match_brace(spec, i + 1)
          if e then i = e end
        end
      end
      i = i + 1
    end
    return cols
  end

  local RULES = { hline = true, toprule = true, midrule = true, bottomrule = true }
  local function strip_rules(row)
    local count = 0
    local s = row
    s = s:gsub("\\hline", function() count = count + 1; return "" end)
    s = s:gsub("\\toprule[^\n]*", function() count = count + 1; return "" end)
    s = s:gsub("\\midrule[^\n]*", function() count = count + 1; return "" end)
    s = s:gsub("\\bottomrule[^\n]*", function() count = count + 1; return "" end)
    s = s:gsub("\\cline%s*%b{}", function() count = count + 1; return "" end)
    s = s:gsub("\\specialrule%s*%b{}%s*%b{}%s*%b{}", function() count = count + 1; return "" end)
    return s, count
  end

  local function render_tabular(n)
    local spec = n.args[#n.args] or ""
    if n.n == "tabular*" or n.n == "tabularx" then spec = n.args[2] or "" end
    local cols = parse_colspec(spec)
    local rows_raw = S.split_top(n.body, "\\\\")
    local table_el = E("table", { class = "expx-tab", role = "table" })
    table_el.nostream = true
    local tbody = E("tbody")
    append(table_el, tbody)
    local pending_top = 0
    local rows = {}
    for _, r in ipairs(rows_raw) do
      local text, rc = strip_rules(r)
      if trim(text) == "" then
        if #rows > 0 then rows[#rows].rule_after = (rows[#rows].rule_after or 0) + rc
        else pending_top = pending_top + rc end
      else
        rows[#rows + 1] = { text = text, rule_before = rc + pending_top }
        pending_top = 0
      end
    end
    local span_down = {}   -- column -> remaining rows of a multirow
    for ri, row in ipairs(rows) do
      local tr = E("tr")
      if row.rule_before > 0 then tr.a.class = "rule-top" end
      if row.rule_after and row.rule_after > 0 then
        tr.a.class = (tr.a.class and (tr.a.class .. " ") or "") .. "rule-bottom"
      end
      append(tbody, tr)
      local cells = S.split_top(row.text, "&")
      local ci = 1
      for _, cell in ipairs(cells) do
        while span_down[ci] and span_down[ci] > 0 do span_down[ci] = span_down[ci] - 1; ci = ci + 1 end
        local nodes = parse(cell)
        local colspan, align, rowspan = 1, nil, nil
        -- \multicolumn{n}{spec}{text}
        local first
        for _, nd in ipairs(nodes) do
          if nd.t == "cmd" or nd.t == "text" and nd.s:find("%S") then first = nd; break end
          if nd.t ~= "text" then first = nd; break end
        end
        local cellnodes = nodes
        if first and first.t == "cmd" and first.n == "multicolumn" then
          colspan = tonumber(trim(first.a[1] or "1")) or 1
          local sp = parse_colspec(first.a[2] or "")
          align = sp[1] and sp[1].a
          cellnodes = first.a[3] or {}
        elseif first and first.t == "cmd" and first.n == "multirow" then
          rowspan = tonumber(trim(first.a[1] or "1")) or 1
          cellnodes = first.a[3] or {}
        end
        local col = cols[ci]
        local a = align or (col and col.a) or "l"
        local td = E("td", { class = "al-" .. ((a == "c") and "center" or (a == "r") and "right" or "left"),
                             colspan = (colspan > 1) and colspan or nil, rowspan = rowspan })
        if col and col.bl then td.a.class = td.a.class .. " bl" end
        if col and col.br then td.a.class = td.a.class .. " br" end
        if col and col.w then
          local w = S.css_length(col.w)
          if w then td.a.style = "min-width:" .. w end
        end
        append(tr, td)
        with_block(td, function() S.render(cellnodes) end)
        -- if there is only one paragraph, drop the <p>
        if #td.c == 1 and td.c[1].tag == "p" then
          local p = td.c[1]
          td.c = p.c
          for _, ch in ipairs(td.c) do ch.parent = td end
        end
        if rowspan and rowspan > 1 then
          for k = 0, colspan - 1 do span_down[ci + k] = rowspan - 1 end
        end
        ci = ci + colspan
      end
    end
    return table_el
  end
  ENV.tabular = function(n)
    local wrap = E("div", { class = "expx-tabwrap", tabindex = "0", role = "region" })
    wrap.nostream = true
    local tb = render_tabular(n)
    append(wrap, tb)
    if S.curfloat then block(wrap) else
      -- inline tabular: inside the paragraph, as a block
      block(wrap)
    end
  end
  ENV["tabular*"] = ENV.tabular; ENV.tabularx = ENV.tabular; ENV.array = ENV.tabular
  ENV.longtable = ENV.tabular

  ----------------------------------------------------------------------
  -- figures and floating tables
  ----------------------------------------------------------------------
  S.curfloat = nil
  local function float_env(kind)
    return function(n)
      local fig = E("figure", { class = "expx-float expx-" .. kind })
      fig.nostream = true
      push(fig)
      local saved = S.curfloat
      S.curfloat = { kind = kind, el = fig }
      S.set_target(fig, nil, kind)
      scoped(function() S.render(parse(n.body)) end)
      S.curfloat = saved
      pop()
    end
  end
  ENV.figure = float_env("figure"); ENV["figure*"] = ENV.figure
  ENV.table = float_env("table"); ENV["table*"] = ENV.table
  ENV.wrapfigure = float_env("figure"); ENV.sidewaysfigure = ENV.figure; ENV.sidewaystable = ENV.table
  ENV.subfigure = function(n)
    local w = S.css_length(n.args and n.args[1] or "")
    local el = E("div", { class = "expx-subfig", style = w and ("width:" .. w) or nil })
    push(el)
    scoped(function() S.render(parse(n.body)) end)
    pop()
  end
  ENV.subtable = ENV.subfigure

  function S.caption(n, kind)
    local f = S.curfloat
    kind = kind or (f and f.kind) or "figure"
    local numid, numtok
    if not n.star then
      step(kind)
      numid, numtok = newnum(the(kind))
    end
    local cap = E("figcaption", { class = "expx-caption" })
    local fname = (conv.defs or {})[kind .. "name"]
    local nm = E("span", { class = "expx-capname" })
    if fname then with_inline(nm, function() S.render(parse(fname.body)) end)
    else append(nm, TXT(ui[kind] or kind)) end
    append(cap, nm)
    if numtok then
      append(cap, TXT(" "))
      append(cap, E("span", { class = "expx-capnum" }, TXT(numtok)))
    end
    append(cap, TXT(": "))
    local body = E("span", { class = "expx-captext" })
    append(cap, body)
    with_inline(body, function() S.render(n.a[2] or n.a[1] or {}) end)
    if f then append(f.el, cap) else block(cap) end
    S.end_par()
    if numid then
      local tgt = f and f.el or cap
      S.set_target(tgt, numid, kind)
    end
  end

  ----------------------------------------------------------------------
  -- bibliography
  ----------------------------------------------------------------------
  S.bibitems = {}
  local function bibliography_env(n)
    local refname = (conv.defs or {}).refname or (conv.defs or {}).bibname
    local h = E("h2", { class = "expx-sec expx-refs", id = "expx-refs" })
    if refname then with_inline(h, function() S.render(parse(refname.body)) end)
    else append(h, TXT(ui.references)) end
    block(h)
    S.headings[#S.headings + 1] = { level = 1, id = "expx-refs", numtok = nil, title = parse(ui.references),
                                    el = h, numbered = false, hl = 2, plain = refname and refname.body or ui.references }
    local nodes = parse(n.body)
    local items, pre = {}, {}
    local cur
    for _, nd in ipairs(nodes) do
      if nd.t == "cmd" and nd.n == "bibitem" then
        cur = { label = nd.o and nd.o[1] or nil, key = nd.a[1] or "", nodes = {} }
        items[#items + 1] = cur
      elseif cur then cur.nodes[#cur.nodes + 1] = nd end
    end
    local ol = E("ol", { class = "expx-bib", role = "list" })
    push(ol)
    for i, it in ipairs(items) do
      local li = E("li", { id = "bib-" .. it.key, class = "expx-bibitem" })
      append(ol, li)
      local numtxt = tostring(i)
      local lbl = E("span", { class = "expx-lbl" })
      append(lbl, TXT("[" .. numtxt .. "]"))
      append(li, lbl)
      local body = E("div", { class = "expx-li-body" })
      append(li, body)
      S.bibitems[it.key] = { n = i, label = it.label, el = li }
      with_block(body, function() S.render(it.nodes) end)
      for k = #body.c, 1, -1 do
        local ch = body.c[k]
        if ch.tag == "p" and #ch.c == 0 then table.remove(body.c, k) end
      end
    end
    pop()
  end
  ENV.thebibliography = bibliography_env

  function S.bibliography(names)
    if conv.bbl then
      local env = conv.bbl:match("\\begin%s*{thebibliography}%s*%b{}(.*)\\end%s*{thebibliography}")
      if env then
        local body = T.protect_verbatim(env, T.verbstore)
        bibliography_env({ body = body, n = "thebibliography" })
        return
      end
    end
    warn("nobbl", "no .bbl file found for \\bibliography{" .. names .. "} (run bibtex/biber and convert again)")
  end

  ----------------------------------------------------------------------
  -- final resolution: numbers, references, citations, notes, contents
  ----------------------------------------------------------------------
  local function kindname(info)
    if not info then return nil end
    if info.kind == "section" then
      local nm = info.name
      if nm == "chapter" then return ui.chapter end
      if nm == "part" then return ui.part end
      if S.appendix and false then return ui.appendix end
      return ui.section
    elseif info.kind == "equation" then return ui.equation
    elseif info.kind == "figure" then return ui.figure
    elseif info.kind == "table" then return ui.table
    elseif info.kind == "theorem" then return info.name and plain_title and nil or info.name
    end
    return nil
  end

  function S.resolve()
    local aux = conv.aux or { labels = {}, bibcite = {} }
    -- 1. numbers from the .aux rule over labelled constructs
    local mismatches = 0
    for key, info in pairs(S.labels) do
      local a = aux.labels[key]
      if a and info.numid and a.num and a.num ~= "" then
        local mine = S.numtext[info.numid]
        if mine ~= a.num then
          S.numover[info.numid] = a.num
          mismatches = mismatches + 1
          if mismatches <= 5 then
            warn("num:" .. key, "numbering of '" .. key .. "': LaTeX says " .. a.num .. ", the converter counted " ..
              tostring(mine) .. " (using LaTeX's number)")
          end
        end
      end
    end
    if mismatches > 5 then warn("num-more", (mismatches - 5) .. " more numbering differences (using LaTeX's numbers)") end
    -- 2. references
    local pagelabel = conv.labelpage
    for _, r in ipairs(S.refs) do
      local info = S.labels[r.key]
      local a = aux.labels[r.key]
      local numtxt
      if a and a.num and a.num ~= "" then numtxt = a.num
      elseif info and info.numid then numtxt = S.numtext[info.numid] end
      local mode = r.mode
      if mode == "pageref" then
        local pg = pagelabel(r.key)
        r.txt.text = pg and tostring(pg) or "?"
        r.a.a.href = pg and ("#expx-p" .. pg) or "#"
        r.a.a["data-ref"] = nil
        r.a.a["data-page"] = pg
      elseif not numtxt then
        r.txt.text = "?"
        warn("ref:" .. r.key, "reference to undefined label '" .. r.key .. "'")
        r.a.a.class = "expx-ref expx-undefined"
      elseif mode == "eqref" then r.txt.text = "(" .. numtxt .. ")"
      elseif mode == "autoref" then
        local kn = kindname(info) or (info and info.name and plain_text) or ""
        if info and info.kind == "theorem" and info.name then
          local tmp = E("span")
          with_inline(tmp, function() S.render(parse(info.name)) end)
          local function flat(el, out)
            for _, ch in ipairs(el.c) do
              if ch.text then out[#out + 1] = ch.text elseif ch.c then flat(ch, out) end
            end
            return out
          end
          kn = table.concat(flat(tmp, {}))
        end
        if r.extra and r.extra.lower then kn = kn:lower() end
        if r.extra and r.extra.notype then kn = "" end
        r.txt.text = (kn ~= "" and (kn .. "\u{A0}") or "") .. numtxt
      elseif mode == "nameref" then
        r.txt.text = numtxt
      else
        r.txt.text = numtxt
      end
    end
    -- 3. citations
    for _, c in ipairs(S.cites) do
      local b = S.bibitems[c.key]
      local bc = aux.bibcite[c.key]
      local txt
      if bc then txt = bc
      elseif b then txt = b.label and trim(b.label) or tostring(b.n) end
      if not txt then
        txt = "?"
        warn("cite:" .. c.key, "citation of '" .. c.key .. "' has no entry in the bibliography")
        c.a.a.class = "expx-ref expx-undefined"
      end
      c.txt.text = txt
      if not b then c.a.a.href = "#" end
    end
    -- 4. "see expanded, p. X" notes (ref template)
    for _, xn in ipairs(S.xnotes or {}) do
      local pg = pagelabel(xn.key)
      if pg and conv.texts and conv.texts.ref then
        -- the link keeps the item number, so #2 is empty here: "3" + " of the expanded document, p. 5"
        local sp = xn.el
        sp.c = {}
        append(sp, TXT(" "))
        local inner = E("span")
        append(sp, inner)
        render_template(inner, conv.texts.ref, { tostring(pg), "" })
      end
    end
    -- 5. number tokens in texts and attributes
    local function num_sub(s)
      return (s:gsub("\1N(%d+)\2", function(id)
        id = tonumber(id)
        return S.numover[id] or S.numtext[id] or "?"
      end))
    end
    D.walk(S.root, function(node)
      if node.text then
        if node.text:find("\1", 1, true) then node.text = num_sub(node.text) end
      elseif node.a then
        for k, v in pairs(node.a) do
          if type(v) == "string" and v:find("\1", 1, true) then node.a[k] = num_sub(v) end
        end
      end
    end)
  end

  ----------------------------------------------------------------------
  -- footnotes and contents
  ----------------------------------------------------------------------
  function S.finish_notes()
    local list = {}
    for i = 1, #S.footnotes do if S.footnotes[i] then list[#list + 1] = S.footnotes[i] end end
    if #list == 0 then return nil end
    local sec = E("section", { class = "expx-footnotes", role = "doc-endnotes", ["aria-label"] = ui.notes })
    local h = E("h2", { class = "expx-sec" }, TXT(ui.notes))
    append(sec, h)
    local ol = E("ol", { class = "expx-fnlist" })
    for _, li in ipairs(list) do append(ol, li) end
    append(sec, ol)
    return sec
  end

  function S.build_toc()
    local function flat(nodes)
      return S.plain_text(nodes)
    end
    local function ntok(t)
      return (t:gsub("\1N(%d+)\2", function(id) id = tonumber(id); return S.numover[id] or S.numtext[id] or "?" end))
    end
    local ul = E("ul", { class = "expx-toclist" })
    for _, h in ipairs(S.headings) do
      if h.level <= 3 then
        local li = E("li", { class = "lvl" .. math.max(h.level, 0) })
        local a = E("a", { href = "#" .. h.id })
        if h.numtok then append(a, E("span", { class = "expx-secnum" }, TXT(ntok(h.numtok)))); append(a, TXT(" ")) end
        local sp = E("span")
        append(a, sp)
        with_inline(sp, function()
          if h.plain then S.render(parse(h.plain)) else S.render(h.title) end
        end)
        append(li, a)
        append(ul, li)
      end
    end
    return ul
  end
end
