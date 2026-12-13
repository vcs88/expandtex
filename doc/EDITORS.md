# Using ExpandTeX from an editor (MiKTeX, TeXmaker and others)

ExpandTeX needs **LuaLaTeX** for the collapsed/marked PDFs and the HTML (with pdfLaTeX/XeLaTeX everything is
shown expanded). The build script `expandtex-build.lua` runs on `texlua`, which ships with MiKTeX and TeX Live.
Keep `expandtex.sty`, `expandtex.lua`, `expandtex-build.lua`, `expandtex-html*.lua/css/js` and the `katex` folder
together (next to your document, or in a folder your TeX distribution can find).

## TeXmaker (Windows, MiKTeX)

1. *Options → Configure Texmaker → Commands*: set **LuaLaTeX** to `lualatex -synctex=1 -interaction=nonstopmode %.tex`.
2. In *User → User Commands → Edit User Commands* add (the `%` is the file name without extension):

| Menu name | Command |
|-----------|---------|
| ExpandTeX: all (3 PDFs + HTML) | `texlua "expandtex-build.lua" "%"` |
| ExpandTeX: expanded PDF | `texlua "expandtex-build.lua" "%" expanded` |
| ExpandTeX: collapsed PDF | `texlua "expandtex-build.lua" "%" collapsed` |
| ExpandTeX: marked PDF | `texlua "expandtex-build.lua" "%" marked` |
| ExpandTeX: HTML only | `texlua "expandtex-build.lua" "%" html` |
| ExpandTeX: HTML, folder mode | `texlua "expandtex-build.lua" "%" html --folder` |

3. Choose the entry from *User → User Commands*; the script prints one line per output (passes, errors,
   ExpandTeX warnings). Errors point to `document.log`.
4. If MiKTeX asks to install packages on the fly, allow it for the first run.
5. Plain **Quick Build** with LuaLaTeX works too, but produces only the output chosen in
   `\usepackage[output=...]{expandtex}`; the collapsed/marked PDFs need the expanded one built first.

## TeXstudio / VS Code (LaTeX Workshop)

TeXstudio: *Options → Configure → Commands → User commands*, same command line as above (`%` becomes `?me`; use
`texlua "expandtex-build.lua" "?me)"` style placeholders as your version expects).
LaTeX Workshop: add a recipe `{ "name": "expandtex", "tools": ["expandtex"] }` with the tool
`{ "name": "expandtex", "command": "texlua", "args": ["expandtex-build.lua", "%DOCFILE%"] }`.

## latexmk

latexmk builds one output at a time. Use the script for all outputs, or per output:

    latexmk -lualatex "\def\expxoutput{expanded}\input{doc}"

(the expanded run must come first and be repeated after edits; the script does this for you).

## Script options

    texlua expandtex-build.lua document [expanded|collapsed|marked|html ...] [--engine=lualatex]
                                        [--max-passes=5] [--clean] [--single|--folder|--cdn] [--math=...] [--svg=...]

Passes are repeated until `.aux` and `.expx` stop changing (like latexmk). Exit code is 0 only if every
output had no LaTeX errors. `--clean` removes `.aux/.log/.toc/.out/.bbl/.blg/.pdf` (it keeps `.expx`/`.expxp`).

## Layout packages (geometry, fancyhdr)

Page numbers of all outputs follow the expanded PDF, so **paper size, margins and font size must be identical in
the three runs**. Set them in the preamble without testing `\expxoutput`. ExpandTeX records them (paper, text block, margins, `\headheight`, `\headsep`, `\footskip`, font size — so `fancyhdr` changes are covered) in the expanded
run (`.expx`) and warns in the other runs ("The page layout differs from the expanded PDF") if they changed.
With `fancyhdr`, `\thepage` in headers/footers shows the expanded page numbers in every output; do not
put mode-dependent content in the header height.

## Checking the installation

    texlua tests/run-tests.lua

builds the test documents in `tests/_work` and checks pages, boxes, sections and the HTML markers.
