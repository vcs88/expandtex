-- expandtex-html-svg.lua -- figures and formulas as TeX-made SVG
-- Chain: standalone + latex -> dvisvgm (fonts become outlines);
-- fallback: pdflatex/lualatex -> pdftocairo -svg. Without tools: returns nil (the caller warns).
local M = {}
local IS_WIN = package.config:sub(1, 1) == "\\"
local cachedir = "expandtex-svg-cache"
M.preamble = ""   -- document packages (set by the main program)

local function q(p) return '"' .. p .. '"' end
local function exists_cmd(cmd)
  local line = IS_WIN and ("where " .. cmd .. " >nul 2>nul") or ("command -v " .. cmd .. " >/dev/null 2>&1")
  local ok = os.execute(line)
  return ok == true or ok == 0
end
local tools
local function detect()
  if tools then return tools end
  tools = { dvisvgm = exists_cmd("dvisvgm"), pdftocairo = exists_cmd("pdftocairo"),
            latex = exists_cmd("latex"), pdflatex = exists_cmd("pdflatex") }
  return tools
end
function M.available() local t = detect(); return (t.dvisvgm and t.latex) or (t.pdftocairo and t.pdflatex) or t.pdftocairo end

local function mkdir(p)
  os.execute(IS_WIN and ('mkdir ' .. q(p) .. ' 2>nul') or ('mkdir -p ' .. q(p) .. ' 2>/dev/null'))
end
local function read(p) local f = io.open(p, "rb"); if not f then return nil end local s = f:read("a"); f:close(); return s end
local function write(p, s) local f = io.open(p, "wb"); if not f then return false end f:write(s); f:close(); return true end
local function hash(s)
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
  return string.format("%08x%d", h, #s)
end
local function clean_svg(s)
  s = s:gsub("<%?xml.-%?>%s*", ""):gsub("<!DOCTYPE.->%s*", ""):gsub("<!%-%-.-%-%->%s*", "")
  -- duplicate ids across several inline SVGs: prefix them
  return s
end
local function quiet() return IS_WIN and " >nul 2>nul" or " >/dev/null 2>&1" end
local function inside(dir, cmd)
  if IS_WIN then return 'cd /d ' .. q(dir) .. ' && ' .. cmd end
  return 'cd ' .. q(dir) .. ' && ' .. cmd
end

-- tex: full text of a standalone document
local function tex_to_svg(texsrc)
  local t = detect()
  local key = hash(texsrc)
  mkdir(cachedir)
  local svgf = cachedir .. "/" .. key .. ".svg"
  local cached = read(svgf)
  if cached then return clean_svg(cached) end
  local texf = key .. ".tex"
  write(cachedir .. "/" .. texf, texsrc)
  if t.dvisvgm and t.latex then
    os.execute(inside(cachedir, "latex -interaction=nonstopmode -halt-on-error " .. texf .. quiet()))
    os.execute(inside(cachedir, "dvisvgm --no-fonts --exact-bbox -o " .. key .. ".svg " .. key .. ".dvi" .. quiet()))
  elseif t.pdftocairo and t.pdflatex then
    os.execute(inside(cachedir, "pdflatex -interaction=nonstopmode -halt-on-error " .. texf .. quiet()))
    os.execute(inside(cachedir, "pdftocairo -svg " .. key .. ".pdf " .. key .. ".svg" .. quiet()))
  end
  local s = read(svgf)
  if not s then return nil end
  return clean_svg(s)
end

function M.convert_source(code, envname, opts)
  if opts and opts.svg == "off" then return nil end
  if not M.available() then return nil end
  local doc = "\\documentclass[border=2pt]{standalone}\n" .. M.preamble ..
    "\n\\begin{document}\n" .. code .. "\n\\end{document}\n"
  return tex_to_svg(doc)
end

function M.convert_math(tex, display, opts)
  if not M.available() then return nil end
  local body = display and ("\\[" .. tex .. "\\]") or ("$" .. tex .. "$")
  local doc = "\\documentclass[border=1pt]{standalone}\n\\usepackage{amsmath,amssymb,amsfonts,mathtools}\n" ..
    "\\begin{document}\n" .. (display and ("$\\displaystyle " .. tex .. "$") or body) .. "\n\\end{document}\n"
  return tex_to_svg(doc)
end

function M.convert_file(path, ext, opts)
  if opts and opts.svg == "off" then return nil end
  local t = detect()
  if ext == "pdf" and t.pdftocairo then
    mkdir(cachedir)
    local key = hash(path .. (read(path) or ""))
    local out = cachedir .. "/" .. key .. ".svg"
    if not read(out) then os.execute("pdftocairo -svg -f 1 -l 1 " .. q(path) .. " " .. q(out) .. quiet()) end
    local s = read(out)
    return s and clean_svg(s) or nil
  end
  if ext == "eps" and t.dvisvgm then
    mkdir(cachedir)
    local key = hash(path)
    local out = cachedir .. "/" .. key .. ".svg"
    os.execute("dvisvgm --eps --no-fonts -o " .. q(out) .. " " .. q(path) .. quiet())
    local s = read(out)
    return s and clean_svg(s) or nil
  end
  return nil
end
return M
