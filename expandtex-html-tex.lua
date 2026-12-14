-- expandtex-html-tex.lua
-- ExpandTeX 0.5.1 -- LaTeX -> HTML converter: source reading, macros and parser.
-- Runs with `texlua` (ships with MiKTeX and TeX Live); needs neither Python nor Node.
--
-- Stages of this module:
--   1. read_source   : reads the file, resolves \input/\include, protects verbatim, strips comments
--   2. collect_macros: finds \newcommand, \def, \DeclareMathOperator, \newenvironment
--   3. expand        : expands the user's macros in the text (as TeX would)
--   4. parse         : text -> tree of nodes (text, cmd, env, math, group, par, br)

local M = {}

----------------------------------------------------------------------
-- utilities
----------------------------------------------------------------------
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
M.trim = trim

local warned = {}
function M.warn(key, msg)
  if key and warned[key] then return end
  if key then warned[key] = true end
  io.stderr:write("expandtex-html: warning: ", msg, "\n")
end

local function read_file(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("a")
  f:close()
  s = s:gsub("\r\n", "\n"):gsub("\r", "\n")
  if s:sub(1, 3) == "\239\187\191" then s = s:sub(4) end
  return s
end
M.read_file = read_file

-- index of the "}" that closes the "{" at s[i] (or nil)
local function match_brace(s, i)
  local depth, pos = 0, i
  while true do
    local a = s:find("[{}\\]", pos)
    if not a then return nil end
    local c = s:byte(a)
    if c == 92 then pos = a + 2
    elseif c == 123 then depth = depth + 1; pos = a + 1
    else
      depth = depth - 1
      if depth == 0 then return a end
      pos = a + 1
    end
  end
end
M.match_brace = match_brace

-- index of the "]" that closes the "[" at s[i] (nested braces are skipped)
local function match_bracket(s, i)
  local pos = i + 1
  while true do
    local a = s:find("[%[%]{\\]", pos)
    if not a then return nil end
    local c = s:byte(a)
    if c == 92 then pos = a + 2
    elseif c == 123 then
      local e = match_brace(s, a)
      if not e then return nil end
      pos = e + 1
    elseif c == 93 then return a
    else pos = a + 1 end
  end
end
M.match_bracket = match_bracket

-- skips spaces (and at most one line break) starting at i
local function skip_ws(s, i)
  local _, e = s:find("^[ \t]*\n?[ \t]*", i)
  -- a blank line (paragraph) stops it
  local j = e + 1
  if s:sub(i, e):find("\n[ \t]*\n") then return i end
  return j
end

-- reads a mandatory argument: a {..} group or a single token
local function read_arg(s, i)
  i = skip_ws(s, i)
  local c = s:sub(i, i)
  if c == "{" then
    local e = match_brace(s, i)
    if not e then return s:sub(i + 1), #s + 1 end
    return s:sub(i + 1, e - 1), e + 1
  elseif c == "\\" then
    local name = s:match("^\\([%a@]+)", i)
    if name then return "\\" .. name, i + 1 + #name end
    return s:sub(i, i + 1), i + 2
  elseif c == "" then
    return "", i
  else
    return c, i + 1
  end
end

-- reads an optional [..] (after spaces); returns the content or nil
local function read_opt(s, i)
  local j = skip_ws(s, i)
  if s:sub(j, j) == "[" then
    local e = match_bracket(s, j)
    if e then return s:sub(j + 1, e - 1), e + 1 end
  end
  return nil, i
end
M.read_arg, M.read_opt, M.skip_ws = read_arg, read_opt, skip_ws

----------------------------------------------------------------------
-- 1. source reading
----------------------------------------------------------------------
local VERBENVS = { verbatim = true, ["verbatim*"] = true, Verbatim = true, lstlisting = true,
                   minted = true, comment = true, filecontents = true, ["filecontents*"] = true }

-- Protects verbatim environments and \verb: the content becomes a \1V<n>\2 marker
function M.protect_verbatim(s, store)
  -- \verb<delim>...<delim>
  s = s:gsub("\\verb(%*?)([^%a%s%*])(.-)%2", function(star, d, body)
    store[#store + 1] = { kind = "verb", body = body }
    return "\1V" .. #store .. "\2"
  end)
  -- environments
  local out, i = {}, 1
  while true do
    local a, b, name = s:find("\\begin%s*{([%w%*]+)}", i)
    if not a then out[#out + 1] = s:sub(i); break end
    if VERBENVS[name] then
      local endpat = "\\end%s*{" .. name:gsub("%*", "%%*") .. "}"
      local ea, eb = s:find(endpat, b + 1)
      if ea then
        local after = s:match("^[ \t]*(%b[])", b + 1)    -- [options] of lstlisting
        local bodystart = b + 1
        local opt
        if after then opt = after:sub(2, -2); bodystart = b + 1 + #(s:match("^([ \t]*%b[])", b + 1)) end
        local body = s:sub(bodystart, ea - 1)
        body = body:gsub("^\n", "")
        store[#store + 1] = { kind = "env", name = name, body = body, opt = opt }
        out[#out + 1] = s:sub(i, a - 1)
        out[#out + 1] = "\1V" .. #store .. "\2"
        i = eb + 1
      else
        out[#out + 1] = s:sub(i, b); i = b + 1
      end
    else
      out[#out + 1] = s:sub(i, b); i = b + 1
    end
  end
  return table.concat(out)
end

-- Strips comments (unescaped %). "abc%\n   def" becomes "abcdef" (as in TeX).
function M.strip_comments(s)
  local lines = {}
  for line in (s .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  local out = {}
  local join = false
  for idx, line in ipairs(lines) do
    if join then line = line:gsub("^[ \t]+", "") end
    -- finds the first unescaped %
    local cut
    local pos = 1
    while true do
      local a = line:find("[\\%%]", pos)
      if not a then break end
      if line:byte(a) == 92 then pos = a + 2
      else cut = a; break end
    end
    if cut then
      line = line:sub(1, cut - 1)
      local nxt = lines[idx + 1]
      join = (nxt ~= nil) and not nxt:find("^[ \t]*$")
    else
      join = false
    end
    out[#out + 1] = line
    out[#out + 1] = join and "" or "\n"
  end
  return table.concat(out)
end

local function dirname(p) return p:match("^(.*)[/\\][^/\\]*$") or "." end
M.dirname = dirname

-- reads the file and resolves \input, \include and \subfile (recursively)
function M.read_source(path, depth, seen)
  depth = depth or 0
  seen = seen or {}
  local s = read_file(path)
  if not s then return nil end
  local store = M.verbstore
  s = M.protect_verbatim(s, store)
  s = M.strip_comments(s)
  if depth < 12 then
    local base = dirname(path)
    s = s:gsub("\\(%a+)%s*(%b{})", function(cmd, arg)
      if cmd == "input" or cmd == "include" or cmd == "subfile" or cmd == "InputIfFileExists" then
        local name = arg:sub(2, -2):gsub("^%s+", ""):gsub("%s+$", "")
        local cands = { name, name .. ".tex" }
        for _, c in ipairs(cands) do
          local full = (base == "." and "" or base .. "/") .. c
          if not seen[full] then
            local f = io.open(full, "rb")
            if f then
              f:close()
              local sub = M.read_source(full, depth + 1, seen)
              if sub then
                if cmd == "include" then return "\\clearpage " .. sub .. " \\clearpage " end
                return sub
              end
            end
          end
        end
        M.warn("input:" .. name, "could not find the file '" .. name .. "' (\\" .. cmd .. ")")
        return ""
      end
    end)
    -- \input file (without braces)
    s = s:gsub("\\input%s+([%w%._%-/]+)", function(name)
      local full = (base == "." and "" or base .. "/") .. name
      for _, c in ipairs({ full, full .. ".tex" }) do
        local f = io.open(c, "rb")
        if f then f:close(); return M.read_source(c, depth + 1, seen) or "" end
      end
    end)
  end
  return s
end

----------------------------------------------------------------------
-- 2. macro definitions
----------------------------------------------------------------------
-- defs[name] = { n=, opt=<default or nil>, body= }     macros
-- envs[name] = { n=, opt=, b=<begin code>, e=<end code> }
function M.collect_macros(s, defs, envs)
  local out, i = {}, 1
  local function addmacro(name, n, opt, body, force)
    if force or not defs[name] then defs[name] = { n = n, opt = opt, body = body } end
  end
  while true do
    local a = s:find("\\", i, true)
    if not a then out[#out + 1] = s:sub(i); break end
    local name = s:match("^\\([%a@]+)", a)
    local handled = false
    if name == "newcommand" or name == "renewcommand" or name == "providecommand"
       or name == "NewDocumentCommand" or name == "DeclareRobustCommand" then
      local j = a + 1 + #name
      if s:sub(j, j) == "*" then j = j + 1 end
      local mname, j2 = read_arg(s, j)
      mname = mname:match("^\\([%a@]+)$") or mname:match("^\\(.)$")
      if mname and name ~= "NewDocumentCommand" then
        local nstr, j3 = read_opt(s, j2)
        local n = tonumber(nstr or "0") or 0
        local dflt, j4 = read_opt(s, j3)
        local body, j5 = read_arg(s, j4)
        if name == "providecommand" then
          if defs[mname] == nil then defs[mname] = { n = n, opt = dflt, body = body } end
        else
          defs[mname] = { n = n, opt = dflt, body = body }
        end
        out[#out + 1] = s:sub(i, a - 1)
        i = j5; handled = true
      elseif mname and name == "NewDocumentCommand" then
        -- \NewDocumentCommand{\name}{m O{x} m}{body}: only m and O{..} arguments
        local spec, j3 = read_arg(s, j2)
        local body, j4 = read_arg(s, j3)
        local n, opt, star = 0, nil, false
        do
          local k = 1
          while k <= #spec do
            local c = spec:sub(k, k)
            if c == "m" or c == "M" then n = n + 1; k = k + 1
            elseif c == "s" then star = true; k = k + 1
            elseif c == "O" or c == "o" then
              k = k + 1
              local dv
              if c == "O" and spec:sub(k, k) == "{" then
                local e = match_brace(spec, k)
                if e then dv = spec:sub(k + 1, e - 1); k = e + 1 end
              end
              if n == 0 then n = n + 1; opt = dv or "" end
            else k = k + 1 end
          end
        end
        defs[mname] = { n = n, opt = opt, body = body, star = star }
        out[#out + 1] = s:sub(i, a - 1)
        i = j4; handled = true
      end
    elseif name == "def" or name == "gdef" or name == "edef" or name == "xdef" then
      local j = a + 1 + #name
      local mname = s:match("^%s*\\([%a@]+)", j)
      if mname then
        local _, e = s:find("^%s*\\[%a@]+", j)
        local params = s:match("^(#%d)", e + 1) and s:match("^([#%d]*)", e + 1) or ""
        local nargs = 0
        for _ in params:gmatch("#%d") do nargs = nargs + 1 end
        local k = e + 1 + #params
        if s:sub(k, k) == "{" then
          local e2 = match_brace(s, k)
          if e2 then
            defs[mname] = { n = nargs, body = s:sub(k + 1, e2 - 1) }
            out[#out + 1] = s:sub(i, a - 1)
            i = e2 + 1; handled = true
          end
        end
      end
    elseif name == "DeclareMathOperator" then
      local j = a + #name + 1
      if s:sub(j, j) == "*" then j = j + 1; end
      local star = s:sub(a + #name + 1, a + #name + 1) == "*"
      local mname, j2 = read_arg(s, j)
      local text, j3 = read_arg(s, j2)
      mname = mname:match("^\\([%a@]+)$")
      if mname then
        defs[mname] = { n = 0, body = "\\operatorname" .. (star and "*" or "") .. "{" .. text .. "}" }
        out[#out + 1] = s:sub(i, a - 1)
        i = j3; handled = true
      end
    elseif name == "newenvironment" or name == "renewenvironment" then
      local j = a + 1 + #name
      if s:sub(j, j) == "*" then j = j + 1 end
      local ename, j2 = read_arg(s, j)
      local nstr, j3 = read_opt(s, j2)
      local dflt, j4 = read_opt(s, j3)
      local b, j5 = read_arg(s, j4)
      local e, j6 = read_arg(s, j5)
      envs[ename] = { n = tonumber(nstr or "0") or 0, opt = dflt, b = b, e = e }
      out[#out + 1] = s:sub(i, a - 1)
      i = j6; handled = true
    elseif name == "let" then
      local a1, b1, n1, n2 = s:find("^\\let%s*\\([%a@]+)%s*=?%s*\\([%a@]+)", a)
      if a1 then
        if defs[n2] then defs[n1] = defs[n2] else defs[n1] = { n = 0, body = "\\" .. n2 } end
        out[#out + 1] = s:sub(i, a - 1)
        i = b1 + 1; handled = true
      end
    end
    if not handled then
      out[#out + 1] = s:sub(i, a)
      i = a + 1
    end
  end
  return table.concat(out)
end

----------------------------------------------------------------------
-- 3. macro expansion
----------------------------------------------------------------------
local function subst_args(body, args)
  body = body:gsub("##", "\0")
  body = body:gsub("#(%d)", function(d) return args[tonumber(d)] or "" end)
  return (body:gsub("%z", "#"))
end

local function expand_env_code(code, args)
  return subst_args(code, args)
end

-- macros whose body uses these control words are not reproduced (see M.expand)
local UNSUPPORTED = { "loop", "repeat", "advance", "multiply", "divide", "whiledo", "foreach", "@for",
  "@whilenum", "ifnum", "ifdim", "ifodd", "numexpr", "dimexpr", "setcounter", "addtocounter", "stepcounter",
  "refstepcounter", "arabic", "roman", "Roman", "alph", "Alph", "value", "the",
  -- conditionals and token tricks (the converter would print both branches)
  "ifthenelse", "IfBooleanTF", "IfBooleanT", "IfBooleanF", "IfNoValueTF", "IfNoValueT", "IfNoValueF",
  "IfValueTF", "IfValueT", "IfValueF", "ifx", "iftrue", "iffalse", "if", "ifcat", "ifcase", "ifdefined",
  "ifdef", "ifundef", "ifstrequal", "ifstrempty", "ifcsname", "ifmmode", "ifvmode", "ifhmode", "ifinner",
  "IfStrEq", "IfStrEqF", "IfStrEqT", "IfStrEqTF", "IfEmptyTF", "ifblank", "notblank", "@ifnextchar",
  "@ifstar", "@ifundefined", "csname", "expandafter", "noexpand", "futurelet", "afterassignment" }
-- \xspace: replaced by a marker (\3) that html.lua turns into a space, or nothing before punctuation
function M.xspace_mark(body)
  return (body:gsub("\\xspace%f[^%a]", "\3"))
end
function M.unsupported_primitive(body)
  for _, w in ipairs(UNSUPPORTED) do
    if body:find("\\" .. w:gsub("@", "%%@") .. "%f[^%a@]") then return w end
  end
  return nil
end

function M.expand(s, defs, envs, depth)
  depth = depth or 0
  if depth > 40 then
    M.warn("expand-depth", "macro expansion too deep (recursive macro?)")
    return s
  end
  local out, i = {}, 1
  while true do
    local a = s:find("\\", i, true)
    if not a then out[#out + 1] = s:sub(i); break end
    out[#out + 1] = s:sub(i, a - 1)
    local name = s:match("^\\([%a@]+)", a)
    if not name then
      out[#out + 1] = s:sub(a, a + 1); i = a + 2
    else
      local after = a + 1 + #name
      local def = defs[name]
      if def and not (def.noexpand) then
        local args, j = {}, after
        -- TeX ignores spaces after a control word
        local _, e = s:find("^[ \t]*", after)
        j = e + 1
        if def.star and s:sub(j, j) == "*" then j = j + 1 end
        if def.n > 0 then
          local first = 1
          if def.opt ~= nil then
            local o, jj = read_opt(s, j)
            if o then args[1] = o; j = jj else args[1] = def.opt end
            first = 2
          end
          for k = first, def.n do
            local arg, jj = read_arg(s, j)
            args[k] = arg; j = jj
          end
        else
          -- without arguments: the following space is swallowed by TeX; we keep the usual "{}"
        end
        local bad = M.unsupported_primitive(def.body)
        if bad then
          -- the macro uses loops/counters/conditionals, which the converter does not execute:
          -- reproducing only part of it would leave stray text in the page
          M.warn("macro:" .. name, "macro \\" .. name .. " uses \\" .. bad ..
            ", which the HTML conversion does not execute; the text it produces is NOT reproduced in the HTML " ..
            "(the PDFs are not affected). Write the macro without loops or counter conditionals, or write the text directly.")
        else
          out[#out + 1] = M.expand(subst_args(M.xspace_mark(def.body), args), defs, envs, depth + 1)
        end
        i = j
      elseif (name == "begin" or name == "end") and envs then
        local ename, j = s:match("^%s*{([%w%*]+)}()", after)
        local edef = ename and envs[ename]
        if edef then
          if name == "begin" then
            local args, jj = {}, j
            local first = 1
            if edef.n > 0 then
              if edef.opt ~= nil then
                local o, j2 = read_opt(s, jj)
                if o then args[1] = o; jj = j2 else args[1] = edef.opt end
                first = 2
              end
              for k = first, edef.n do
                local arg, j2 = read_arg(s, jj)
                args[k] = arg; jj = j2
              end
            end
            out[#out + 1] = M.expand(expand_env_code(edef.b, args), defs, envs, depth + 1)
            i = jj
          else
            out[#out + 1] = M.expand(edef.e, defs, envs, depth + 1)
            i = j
          end
        else
          out[#out + 1] = "\\" .. name; i = after
        end
      else
        out[#out + 1] = "\\" .. name; i = after
      end
    end
  end
  return table.concat(out)
end

----------------------------------------------------------------------
-- 4. parser
----------------------------------------------------------------------
-- signatures: "*" star | "[" raw optional | "t" parsed text | "r" raw | "k" key
local SIG = {
  part = { "*", "[", "t" }, chapter = { "*", "[", "t" }, section = { "*", "[", "t" },
  subsection = { "*", "[", "t" }, subsubsection = { "*", "[", "t" },
  paragraph = { "*", "[", "t" }, subparagraph = { "*", "[", "t" },
  textbf = { "t" }, textit = { "t" }, textsc = { "t" }, textsf = { "t" }, texttt = { "t" },
  textrm = { "t" }, textup = { "t" }, textsl = { "t" }, textmd = { "t" }, textnormal = { "t" },
  emph = { "t" }, underline = { "t" }, textsuperscript = { "t" }, textsubscript = { "t" },
  mbox = { "t" }, hbox = { "t" }, fbox = { "t" }, text = { "t" }, MakeUppercase = { "t" },
  MakeLowercase = { "t" }, uppercase = { "t" }, lowercase = { "t" }, textsmaller = { "t" },
  textcolor = { "k", "t" }, colorbox = { "k", "t" }, color = { "k" },
  footnote = { "[", "t" }, footnotemark = { "[" }, footnotetext = { "[", "t" }, thanks = { "t" },
  cite = { "[", "[", "k" }, citep = { "[", "[", "k" }, citet = { "[", "[", "k" },
  citealp = { "[", "[", "k" }, citeauthor = { "[", "[", "k" }, citeyear = { "[", "[", "k" },
  nocite = { "k" }, parencite = { "[", "[", "k" }, textcite = { "[", "[", "k" },
  ref = { "k" }, eqref = { "k" }, pageref = { "k" }, autoref = { "k" }, cref = { "k" },
  Cref = { "k" }, nameref = { "k" }, vref = { "k" }, expxref = { "k" }, label = { "k" },
  url = { "r" }, href = { "r", "t" }, hyperref = { "[", "t" }, hypertarget = { "k", "t" },
  includegraphics = { "*", "[", "r" }, caption = { "*", "[", "t" }, captionof = { "k", "t" },
  item = { "[" }, bibitem = { "[", "k" },
  title = { "t" }, author = { "t" }, date = { "t" },
  hspace = { "*", "r" }, vspace = { "*", "r" }, rule = { "[", "r", "r" },
  setlength = { "r", "r" }, addtolength = { "r", "r" }, setcounter = { "r", "r" },
  addtocounter = { "r", "r" }, stepcounter = { "r" }, refstepcounter = { "r" },
  newcounter = { "r", "[" }, bibliographystyle = { "r" }, bibliography = { "r" },
  usepackage = { "[", "r" }, cline = { "r" }, multicolumn = { "r", "r", "t" },
  multirow = { "r", "r", "t" }, parbox = { "[", "r", "t" }, makebox = { "[", "[", "t" },
  framebox = { "[", "[", "t" }, raisebox = { "r", "t" }, lipsum = { "[" },
  phantom = { "t" }, hphantom = { "t" }, vphantom = { "t" }, centerline = { "t" },
  textcolor_ = { "k", "t" }, selectlanguage = { "r" }, foreignlanguage = { "r", "t" },
  texorpdfstring = { "t", "r" }, protect = {}, noindent = {}, indent = {},
  pagestyle = { "r" }, thispagestyle = { "r" }, pagenumbering = { "r" },
  newtheorem = { "*", "r", "[", "r", "[" }, theoremstyle = { "r" }, numberwithin = { "r", "r" },
  expxconfig = { "r" }, expxtext = { "r", "r" }, expxboxlabel = { "r" }, expxmarkedboxlabel = { "r" },
  expxreftext = { "r" }, expxpagemark = { "r" }, expxenvname = { "r", "r" }, expxenv = { "r" },
  index = { "r" }, glossary = { "r" }, linebreak = { "[" }, pagebreak = { "[" },
  nolinebreak = { "[" }, nopagebreak = { "[" }, enlargethispage = { "*", "r" },
  fontsize = { "r", "r" }, acknowledgments = {}, includeonly = { "r" },
  addcontentsline = { "r", "r", "r" }, tableofcontents = {}, listoffigures = {}, listoftables = {},
  mathbb_ = {}, bigskip = {}, medskip = {}, smallskip = {},
}
M.SIG = SIG

-- environments with arguments: "[" optional, "r" raw mandatory
local ENVSIG = {
  theorem = { "[" }, lemma = { "[" }, proposition = { "[" }, corollary = { "[" },
  definition = { "[" }, remark = { "[" }, example = { "[" }, proof = { "[" }, claim = { "[" },
  figure = { "[" }, ["figure*"] = { "[" }, table = { "[" }, ["table*"] = { "[" },
  tabular = { "[", "r" }, ["tabular*"] = { "r", "[", "r" }, tabularx = { "r", "r" },
  array = { "[", "r" }, minipage = { "[", "r" }, thebibliography = { "r" },
  enumerate = { "[" }, itemize = { "[" }, description = { "[" }, multicols = { "r" },
  expbox = { "[" }, abstract = {}, wrapfigure = { "r", "r" },
  tikzpicture = { "[" }, lstlisting = { "[" },
}
M.ENVSIG = ENVSIG

-- environments whose body is always math
local MATHENV = { equation = true, align = true, gather = true, multline = true, eqnarray = true,
                  flalign = true, alignat = true, displaymath = true, math = true,
                  split = true }
M.MATHENV = MATHENV
-- environments (any body) that the converter hands to TeX to become SVG
M.RAWENV = { tikzpicture = true, pgfpicture = true, picture = true, circuitikz = true,
             pspicture = true, forest = true, xy = true, tikzcd = true }

local ENVSTAR_OK = true

-- finds the \end{name} that closes the \begin{name} whose body starts at pos
local function find_end(s, pos, name)
  local depth = 1
  local pb = "\\begin%s*{" .. name:gsub("[%*%-%.]", "%%%0") .. "}"
  local pe = "\\end%s*{" .. name:gsub("[%*%-%.]", "%%%0") .. "}"
  while true do
    local ea, eb = s:find(pe, pos)
    if not ea then return nil end
    local ba, bb = s:find(pb, pos)
    if ba and ba < ea then
      depth = depth + 1; pos = bb + 1
    else
      depth = depth - 1
      if depth == 0 then return ea, eb end
      pos = eb + 1
    end
  end
end
M.find_end = find_end

-- end of a $...$ or $$...$$ formula (first unescaped $)
local function find_dollar(s, pos, dbl)
  while true do
    local a = s:find("[\\%$]", pos)
    if not a then return nil end
    if s:byte(a) == 92 then pos = a + 2
    else
      if dbl then
        if s:sub(a, a + 1) == "$$" then return a end
        pos = a + 1
      else
        return a
      end
    end
  end
end

-- accent (control symbol / word) -> combining mark
local ACC = {
  ["`"] = "\u{300}", ["'"] = "\u{301}", ["^"] = "\u{302}", ["~"] = "\u{303}",
  ["="] = "\u{304}", ["."] = "\u{307}", ['"'] = "\u{308}",
  u = "\u{306}", v = "\u{30C}", H = "\u{30B}", c = "\u{327}", k = "\u{328}",
  r = "\u{30A}", d = "\u{323}", b = "\u{331}",
}
M.ACC = ACC
local PRE = {
  ["\u{300}"] = { A = "À", E = "È", I = "Ì", O = "Ò", U = "Ù", a = "à", e = "è", i = "ì", o = "ò", u = "ù" },
  ["\u{301}"] = { A = "Á", E = "É", I = "Í", O = "Ó", U = "Ú", Y = "Ý", a = "á", e = "é", i = "í",
                  o = "ó", u = "ú", y = "ý", C = "Ć", c = "ć", N = "Ń", n = "ń", S = "Ś", s = "ś",
                  Z = "Ź", z = "ź", L = "Ĺ", l = "ĺ", R = "Ŕ", r = "ŕ" },
  ["\u{302}"] = { A = "Â", E = "Ê", I = "Î", O = "Ô", U = "Û", a = "â", e = "ê", i = "î", o = "ô",
                  u = "û", C = "Ĉ", c = "ĉ", G = "Ĝ", g = "ĝ", H = "Ĥ", h = "ĥ", J = "Ĵ", j = "ĵ",
                  S = "Ŝ", s = "ŝ", W = "Ŵ", w = "ŵ", Y = "Ŷ", y = "ŷ" },
  ["\u{303}"] = { A = "Ã", N = "Ñ", O = "Õ", a = "ã", n = "ñ", o = "õ", I = "Ĩ", i = "ĩ", U = "Ũ", u = "ũ" },
  ["\u{304}"] = { A = "Ā", a = "ā", E = "Ē", e = "ē", I = "Ī", i = "ī", O = "Ō", o = "ō", U = "Ū", u = "ū" },
  ["\u{306}"] = { A = "Ă", a = "ă", E = "Ĕ", e = "ĕ", G = "Ğ", g = "ğ", I = "Ĭ", i = "ĭ", O = "Ŏ", o = "ŏ", U = "Ŭ", u = "ŭ" },
  ["\u{307}"] = { C = "Ċ", c = "ċ", E = "Ė", e = "ė", G = "Ġ", g = "ġ", I = "İ", Z = "Ż", z = "ż" },
  ["\u{308}"] = { A = "Ä", E = "Ë", I = "Ï", O = "Ö", U = "Ü", a = "ä", e = "ë", i = "ï", o = "ö", u = "ü", y = "ÿ", Y = "Ÿ" },
  ["\u{30A}"] = { A = "Å", a = "å", U = "Ů", u = "ů" },
  ["\u{30B}"] = { O = "Ő", o = "ő", U = "Ű", u = "ű" },
  ["\u{30C}"] = { C = "Č", c = "č", D = "Ď", d = "ď", E = "Ě", e = "ě", N = "Ň", n = "ň", R = "Ř",
                  r = "ř", S = "Š", s = "š", T = "Ť", t = "ť", Z = "Ž", z = "ž" },
  ["\u{327}"] = { C = "Ç", c = "ç", S = "Ş", s = "ş", T = "Ţ", t = "ţ", G = "Ģ", g = "ģ", K = "Ķ", k = "ķ",
                  L = "Ļ", l = "ļ", N = "Ņ", n = "ņ", R = "Ŗ", r = "ŗ" },
  ["\u{328}"] = { A = "Ą", a = "ą", E = "Ę", e = "ę", I = "Į", i = "į", U = "Ų", u = "ų" },
}
function M.accent(mark, letter)
  if letter == "\\i" then letter = "i" elseif letter == "\\j" then letter = "j" end
  local t = PRE[mark]
  if t and t[letter] then return t[letter] end
  return letter .. mark
end

local SPECIAL = {
  ae = "æ", AE = "Æ", oe = "œ", OE = "Œ", aa = "å", AA = "Å", o = "ø", O = "Ø",
  l = "ł", L = "Ł", ss = "ß", i = "ı", j = "ȷ", dh = "ð", DH = "Ð", th = "þ", TH = "Þ",
  ng = "ŋ", NG = "Ŋ",
  textbackslash = "\\", textasciitilde = "~", textasciicircum = "^", textunderscore = "_",
  textbar = "|", textless = "<", textgreater = ">", textbullet = "•", textendash = "–",
  textemdash = "—", textquoteleft = "‘", textquoteright = "’", textquotedblleft = "“",
  textquotedblright = "”", ldots = "…", dots = "…", textellipsis = "…", copyright = "©",
  textcopyright = "©", textregistered = "®", texttrademark = "™", S = "§", P = "¶",
  dag = "†", ddag = "‡", pounds = "£", euro = "€", texteuro = "€", textdegree = "°",
  degree = "°", textperthousand = "‰", textonehalf = "½", textonequarter = "¼",
  textthreequarters = "¾", textmu = "µ", guillemotleft = "«", guillemotright = "»",
  guilsinglleft = "‹", guilsinglright = "›", quotedblbase = "„", quotesinglbase = "‚",
  textexclamdown = "¡", textquestiondown = "¿", exclamdown = "¡", questiondown = "¿",
  LaTeX = "LaTeX", TeX = "TeX", LaTeXe = "LaTeX2ε", XeTeX = "XeTeX", LuaTeX = "LuaTeX",
  ["\\"] = nil,
}
M.SPECIAL = SPECIAL
local SYMBOL = { ["&"] = "&", ["%"] = "%", ["$"] = "$", ["#"] = "#", ["_"] = "_", ["{"] = "{", ["}"] = "}",
                 [" "] = " ", [","] = "\u{2009}", [";"] = "\u{2005}", [":"] = "\u{2005}", ["!"] = "",
                 ["/"] = "", ["@"] = "", ["-"] = "\u{AD}", ["|"] = "‖", ["*"] = "" , ["\n"] = " " }
M.SYMBOL = SYMBOL

-- "text" of a single-character command (no arguments): the following letter
local function letter_after(s, j)
  j = skip_ws(s, j)
  local c = s:sub(j, j)
  if c == "{" then
    local e = match_brace(s, j)
    if not e then return "", j + 1 end
    local inner = s:sub(j + 1, e - 1)
    return trim(inner), e + 1
  elseif c == "\\" then
    local nm = s:match("^\\(%a+)", j)
    if nm then return "\\" .. nm, j + 1 + #nm end
    return s:sub(j, j + 1), j + 2
  else
    -- a UTF-8 codepoint
    local ch = s:match("^[%z\1-\127\194-\244][\128-\191]*", j) or c
    return ch, j + #ch
  end
end

local parse

local function parse_args(s, j, sig)
  local args, opts = {}, {}
  local star = false
  for _, kind in ipairs(sig) do
    if kind == "*" then
      local jj = skip_ws(s, j)
      if s:sub(jj, jj) == "*" then star = true; j = jj + 1 end
    elseif kind == "[" then
      local o, jj = read_opt(s, j)
      opts[#opts + 1] = o or false
      j = jj
    elseif kind == "t" then
      local a, jj = read_arg(s, j)
      args[#args + 1] = parse(a)
      j = jj
    elseif kind == "r" then
      local a, jj = read_arg(s, j)
      args[#args + 1] = a
      j = jj
    elseif kind == "k" then
      local a, jj = read_arg(s, j)
      args[#args + 1] = trim(a)
      j = jj
    end
  end
  return args, opts, star, j
end

-- parse(s) -> list of nodes
function parse(s)
  local nodes, buf = {}, {}
  local i, n = 1, #s
  local function flush()
    if #buf > 0 then
      nodes[#nodes + 1] = { t = "text", s = table.concat(buf) }
      buf = {}
    end
  end
  local function push(node) flush(); nodes[#nodes + 1] = node end
  while i <= n do
    local c = s:sub(i, i)
    if c == "\\" then
      local nc = s:sub(i + 1, i + 1)
      local name = s:match("^\\([%a@]+)", i)
      if name then
        local j = i + 1 + #name
        -- ---- accents as control words: \c{c} \v{s} \u{a} \H{o} \k{a} \r{a} \d{o} \b{o}
        if ACC[name] and #name == 1 then
          local nx = s:sub(skip_ws(s, j), skip_ws(s, j))
          if nx == "{" or nx:match("[%a\\]") then
            local letter, jj = letter_after(s, j)
            buf[#buf + 1] = M.accent(ACC[name], letter)
            i = jj
            goto continue
          end
        end
        if SPECIAL[name] then
          buf[#buf + 1] = SPECIAL[name]
          -- eats spaces after the control word
          local _, e = s:find("^[ \t]*", j)
          i = e + 1
          if s:sub(i, i + 1) == "{}" then i = i + 2 end
          goto continue
        end
        if name == "begin" then
          local ename, jj = s:match("^%s*{([^}]*)}()", j)
          if not ename then buf[#buf + 1] = ""; i = j; goto continue end
          ename = trim(ename)
          -- verbatim marker?
          local ea, eb = find_end(s, jj, ename)
          if not ea then
            M.warn("noend:" .. ename, "\\begin{" .. ename .. "} without \\end")
            i = jj; goto continue
          end
          local sig = ENVSIG[ename]
          local args, opts = {}, {}
          local bodystart = jj
          if sig then
            args, opts, _, bodystart = parse_args(s, jj, sig)
            if bodystart > ea then bodystart = jj; args, opts = {}, {} end
          end
          local body = s:sub(bodystart, ea - 1)
          push({ t = "env", n = ename, opt = opts[1] or nil, opts = opts, args = args, body = body })
          i = eb + 1
          goto continue
        elseif name == "end" then
          local _, jj = s:match("^%s*{([^}]*)}()", j)
          i = jj or j
          goto continue
        elseif name == "verb" then
          -- already protected; if anything is left, ignore it
          i = j; goto continue
        end
        local sig = SIG[name]
        if sig then
          local args, opts, star, jj = parse_args(s, j, sig)
          push({ t = "cmd", n = name, a = args, o = opts, star = star })
          i = jj
        else
          -- command without a signature: no arguments (the following groups become "group")
          push({ t = "cmd", n = name, a = {}, o = {} })
          local _, e = s:find("^[ \t]*", j)
          i = e + 1
        end
        goto continue
      else
        -- control symbol
        if nc == "\\" then
          local jj = i + 2
          local star = false
          if s:sub(jj, jj) == "*" then jj = jj + 1 end
          local o, j2 = read_opt(s, jj)
          push({ t = "br", gap = o }); i = j2
        elseif nc == "[" then
          local e = s:find("\\]", i + 2, true)
          if e then push({ t = "math", display = true, tex = s:sub(i + 2, e - 1) }); i = e + 2
          else i = i + 2 end
        elseif nc == "(" then
          local e = s:find("\\)", i + 2, true)
          if e then push({ t = "math", display = false, tex = s:sub(i + 2, e - 1) }); i = e + 2
          else i = i + 2 end
        elseif ACC[nc] then
          local letter, jj = letter_after(s, i + 2)
          buf[#buf + 1] = M.accent(ACC[nc], letter)
          i = jj
        elseif nc == "\n" then
          buf[#buf + 1] = " "; i = i + 2
        elseif SYMBOL[nc] ~= nil then
          buf[#buf + 1] = SYMBOL[nc]; i = i + 2
        else
          buf[#buf + 1] = nc; i = i + 2
        end
        goto continue
      end
    elseif c == "$" then
      if s:sub(i + 1, i + 1) == "$" then
        local e = find_dollar(s, i + 2, true)
        if e then push({ t = "math", display = true, tex = s:sub(i + 2, e - 1) }); i = e + 2
        else buf[#buf + 1] = "$"; i = i + 1 end
      else
        local e = find_dollar(s, i + 1, false)
        if e then push({ t = "math", display = false, tex = s:sub(i + 1, e - 1) }); i = e + 1
        else buf[#buf + 1] = "$"; i = i + 1 end
      end
      goto continue
    elseif c == "{" then
      local e = match_brace(s, i)
      if e then
        push({ t = "group", c = parse(s:sub(i + 1, e - 1)) })
        i = e + 1
      else
        i = i + 1
      end
      goto continue
    elseif c == "}" then
      i = i + 1; goto continue
    elseif c == "\n" then
      local a, b = s:find("^\n[ \t]*\n[%s]*", i)
      if a then push({ t = "par" }); i = b + 1
      else buf[#buf + 1] = " "; i = i + 1 end
      goto continue
    elseif c == "~" then
      buf[#buf + 1] = "\u{A0}"; i = i + 1; goto continue
    elseif c == "-" then
      local a, b = s:find("^%-+", i)
      local k = b - a + 1
      if k == 1 then buf[#buf + 1] = "-"
      elseif k == 2 then buf[#buf + 1] = "–"
      elseif k == 3 then buf[#buf + 1] = "—"
      else buf[#buf + 1] = string.rep("-", k) end
      i = b + 1; goto continue
    elseif c == "`" then
      if s:sub(i, i + 1) == "``" then buf[#buf + 1] = "“"; i = i + 2
      else buf[#buf + 1] = "‘"; i = i + 1 end
      goto continue
    elseif c == "'" then
      if s:sub(i, i + 1) == "''" then buf[#buf + 1] = "”"; i = i + 2
      else buf[#buf + 1] = "’"; i = i + 1 end
      goto continue
    elseif c == "\1" then
      local num, e = s:match("^\1V(%d+)\2()", i)
      if num then
        push({ t = "verb", id = tonumber(num) }); i = e
      else
        i = i + 1
      end
      goto continue
    elseif c == "&" then
      push({ t = "amp" }); i = i + 1; goto continue
    elseif c == "<" or c == ">" then
      buf[#buf + 1] = c; i = i + 1; goto continue
    else
      -- ordinary character (copies the run up to the next special character)
      local a, b = s:find("^[^\\%${}\n~%-`'\1&]+", i)
      if a then buf[#buf + 1] = s:sub(a, b); i = b + 1
      else buf[#buf + 1] = c; i = i + 1 end
    end
    ::continue::
  end
  flush()
  return nodes
end
M.parse = parse

M.verbstore = {}
return M
