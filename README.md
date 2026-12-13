# ExpandTeX 0.5.0

LaTeX package for dense scientific texts: details live in expandable sections, and page
numbers always refer to the fully expanded PDF. From one `.tex` it builds three PDFs:
**expanded**, **collapsed** (details replaced by labels with the expanded page ranges) and
**marked** (mixed: each part keeps its own state), plus an interactive **HTML** version.

Everything is English by default: commands, keys, option values, and the texts and messages
printed by the package.

## Files

| File | Purpose |
|---|---|
| `expandtex.sty` | The package |
| `expandtex.lua` | Pagination data and frame drawing (must sit next to the `.sty`) |
| `expandtex-build.lua`, `build.sh` | Run the compilations in the right order |
| `expandtex-html*.lua`, `.css`, `.js`, `katex/` | HTML converter and its assets |
| `examples/*.tex` | Examples. Copy one next to the package files and run `texlua expandtex-build.lua <name>` |
| `tests/` | Tests and their documents (`texlua tests/run-tests.lua`) |

## Install (MiKTeX)

Files that must be in the same folder as your `.tex`:

- PDFs only: `expandtex.sty`, `expandtex.lua`.
- PDFs and HTML: those two plus `expandtex-build.lua`, `expandtex-html.lua`, `expandtex-html-dom.lua`,
  `expandtex-html-env.lua`, `expandtex-html-pages.lua`, `expandtex-html-render.lua`,
  `expandtex-html-svg.lua`, `expandtex-html-tex.lua`, `expandtex-html.css`, `expandtex-html.js`
  and the `katex/` folder. Without `katex/`, use `--cdn` (formulas load from the internet).

Compile with **LuaLaTeX**. With pdfLaTeX or XeLaTeX the package warns and builds everything expanded.

## Usage

```latex
\documentclass{article}
\usepackage{amsthm}
\usepackage[output=expanded, boxes={section}]{expandtex}
\newtheorem{lemma}{Lemma}

\begin{document}
\section{Results}                       % with boxes={section}, the section is a box
\begin{lemma}[{Zorn's lemma, strong form}, exptype, state=open]
  ...
\end{lemma}
\begin{proof}[exptype]                  % collapsed by default
  ...
\end{proof}

\begin{expbox}                          % an explicit box
  ...
\end{expbox}
\end{document}
```

Syntax rules (each violation is an **error with fix instructions**):

- `exptype` is a bare word; `exptype=value` is an error.
- `state=open` or `state=closed` (default: closed); `state` without `exptype` is an error.
- Title in braces, before the options: `[{Title, with a comma}, exptype]`.
  Without `exptype` the environment is ordinary.
- Every `exptype` environment must be inside a box (`expbox` or `boxes=`).
- Known environments: theorem, lemma, proposition, corollary, definition, remark, example,
  proof, claim, conjecture, notation, property, fact, observation, exercise, problem,
  solution, note, axiom, assumption, hypothesis.
  Others: `\expxenv{name}` in the preamble.

## Build the PDFs

```
texlua expandtex-build.lua doc                 % all three
texlua expandtex-build.lua doc collapsed       % only the collapsed one
```

Outputs: `doc.pdf` (expanded), `doc-collapsed.pdf`, `doc-marked.pdf`. The expanded one is always
built first (it writes `doc.expx`, used for the page ranges). In an editor, set the output by
hand with `lualatex "\def\expxoutput{collapsed}\input{doc}"`.

## Package options

| Option | Values | Default |
|---|---|---|
| `output` | `expanded`, `collapsed`, `marked` | `expanded` |
| `boxes` | list of `chapter`, `section`, `subsection`, `subsubsection` | none |
| `hide-boxes` | `true`/`false` | `false` |
| `pdf-suffix` | `true`/`false` | `true` |
| `ref-alias` | name of the short form of `\expxref` (without backslash), or `none` | `xref` |
| `language` | `auto`, or any TeX language name/code (`german`, `fr`, `portuguese`...) | `auto` |

Output names: the expanded PDF is `document.pdf`; the collapsed and marked PDFs are `document-collapsed.pdf` and `document-marked.pdf`, so the three never overwrite each other and an editor's *View PDF* finds the expanded one. `pdf-suffix=false` keeps `document.pdf` for every output. The collapsed and marked PDFs need `document.expx` from an expanded run: the build script always runs the expanded one first; with a plain editor build, compile `output=expanded` first.

`output=collapsed` closes every part, even those with `state=open` (with a warning).

## Box configuration: `\expxconfig{...}` or `\begin{expbox}[...]`

The most specific wins: keys given in `\begin{expbox}[...]` beat the preamble, only for that box.

| Key | Values | Default |
|---|---|---|
| `border` | `true`, `false` | `true` |
| `thickness` | length | |
| `color`, `background` | xcolor expressions (`blue!60!black`) | |
| `style` | `solid`, `dashed` | `solid` |
| `page-break` | `open` (sides only across a page break), `closed` (full frame on each page) | `open` |
| `padding`, `padding-left/right/top/bottom` | length | |
| `par-indent`, `margin`, `width` | length | |
| `align` | `left`, `center`, `right` | `left` |
| `spacing` | length (minimum 6pt) | |
| `label-align` | `left`, `center`, `right` | `right` |
| `label-style` | font commands, e.g. `\scriptsize\bfseries` | `\footnotesize` |
| `detail-label-align` | `left`, `center`, `right` | `left` |
| `detail-label-style` | font commands | `\footnotesize\itshape` |
| `hide-in-expanded` | `true`, `false` | `false` |

## Labels and texts

**Box label**: top and bottom of each box, printed only when something inside the box is hidden
in that PDF (a box with no `exptype` parts, or with all of them open in the marked PDF, has no label).
**Detail label**: where a collapsed `exptype`
part would be. Change the texts with `\expxtext{name}{template}`; in the template `#1`, `#2`,
`#3` are filled in by the package.

| Name | Used for | `#1` | `#2` | `#3` |
|---|---|---|---|---|
| `boxlabel` / `boxlabel1` | box label (several pages / one page) | page range | approx. collapsed pages | unused |
| `boxlabelm` / `boxlabelm1` | box label in the marked PDF | page range | approx. collapsed pages | closed ranges |
| `detlabel` / `detlabel1` | detail label | title | page range | approx. collapsed pages |
| `ref` | `\expxref{key}` / `\xref{key}`, when the target is hidden | page | item number (as `\ref` prints it) | |
| `backref` | prefix of the "cited on" list of the bibliography, in the collapsed and marked PDFs | unused | unused | unused |
| `pagemark` | page marker (HTML, phase 6) | page | | |

Shortcuts: `\expxboxlabel`, `\expxmarkedboxlabel`, `\expxreftext`, `\expxpagemark`.
`\expxenvname{proof}{Proof}` sets the name shown for an untitled collapsed part.

Priority: the title in braces, then your preamble, then the default text of the language.
If you define only the plural (`boxlabel`), the singular (`boxlabel1`) uses the same template.
The "approx." number is (end − start + 1).

## References and citations

`\ref` and `\pageref` are not changed. To point at something that may be inside a collapsed section, use
`\expxref{key}`. Its short form is `\xref{key}`; choose another name with the package option `ref-alias=name` (for example `ref-alias=eref` gives `\eref{key}`), or `ref-alias=none` for no short form. If the name is already defined, the package prints a warning and does not redefine it.
Put the `\label` on a numbered item (an equation or a theorem), not on the `proof` itself. The command prints:

* target visible in that PDF (and always in the expanded PDF): the normal `\ref`, e.g. `3`;
* target hidden: the `ref` text, by default the number followed by the page of the expanded PDF, e.g.
  `3 of the expanded document, p. 5`. You write the noun, as in `equation~\xref{eq}`.

Change it with `\expxtext{ref}{...}`: `#1` is the page of the expanded PDF and `#2` the item number.

Bibliography back-references (`backref` package, or `hyperref` with `pagebackref=true`): the expanded run records
where each work is cited, and the collapsed and marked runs list those pages, preceded by the `backref` text
(default "in the expanded document, p. "). With `\expxtext{backref}{...}` you choose the text. Tested with
`backref` and BibTeX; `biblatex` was not tested.

## Languages

`language=auto` follows `babel`/`polyglossia`. `language=` also accepts any TeX language name or code
(`german`, `ngerman`, `fr`, `portuguese`, `dutch`...). Without `babel` it uses English. Built-in texts exist in
en, es, fr, de, it, pt; any other language is accepted but uses the English texts and warns once, and you can
translate the texts yourself with `\expxtext`, `\expxenvname` and `\expxpagemark`. Errors and warnings are always
in English. The HTML interface follows the same rule (`--lang=xx`, built in: en, es, fr, de, it, pt, otherwise English).

## Frames and limits

The text flows in real pages inside an indent; LuaLaTeX draws the frame at shipout. `\clearpage`,
floats and nested boxes work inside boxes. When a box crosses a page, the frame stays open (only
the side rules continue). Limits: single column only; the frame is decoration and does not follow
content wider than the box; on the last page of a still-open box the sides run to the bottom of
the body; floats at the top of a page overlap the frame; each box counts as one list level (LaTeX
allows 6); no frames in compatibility mode (pdfLaTeX/XeLaTeX).

## HTML output (0.5.0)

> **Limit: the converter reads the `.tex` file, it does not run TeX.** A macro of yours whose body uses loops,
> counters or conditionals (`\loop`, `\repeat`, `\advance`, `\ifnum`, `\foreach`, `\whiledo`, `\setcounter`,
> `\arabic`, `\ifx`, `\iftrue`, `\ifdefined`, `\ifthenelse`, `\IfBooleanTF`, `\csname`, `\expandafter`...) is
> **not reproduced** in the HTML: the converter prints a warning naming the macro and leaves its text out (the PDFs
> are not affected). Write such macros without them, or write the text directly. `\xspace` is supported.
> Known gaps: `\uppercase`/`\lowercase` do not change the case in the HTML.

`texlua expandtex-build.lua document` now also writes `document.html`. Or run only the converter
(after building the expanded PDF, which writes `document.expx` and `document.expxp`):

    texlua expandtex-html.lua document [--single|--folder|--cdn] [--math=katex|mathjax|svg] [--svg=auto|force|off] [--lang=xx] [--no-markers] [--verbose]

* **Sections**: every expandable section becomes `<details>`, every box a framed `<section>`; the box label
  (pages, approx. collapsed count) updates as you open and close sections.
* **Page markers** of the expanded PDF are always visible: a tick at the break point and `p. N` in the margin
  (a small superscript on narrow screens). Page numbers equal the expanded PDF. Inside a paragraph the
  tick is placed by matching the first words of the PDF page (usually exact to a few words).
* **Math**: KaTeX (bundled in `katex/`, MIT). `--math=svg` turns all formulas into SVG made by TeX;
  `--svg=force` does the same for figures (TikZ, PDF). SVG needs `latex`+`dvisvgm` or `pdflatex`+`pdftocairo`;
  without them a placeholder and a warning are produced.
* **Output**: `--single` (default; one self-contained file, ~1 MB with fonts), `--folder` (page + `name-files/`),
  `--cdn` (KaTeX from a CDN, small file; `--math=mathjax` also uses a CDN).
* **Navigation**: references open their target section and a "back to where you were" button returns to the exact
  position; "of the expanded document, p. X" notes next to references into closed sections; search (`/` to focus, Enter / Shift+Enter,
  opens sections with hits); go to page; expand/collapse all; contents; keyboard and screen-reader support
  (skip link, landmarks, live region); dark mode; narrow screens stack the boxes.
* **Limits**: the converter reads the LaTeX source itself, so it supports the common subset (sections, theorems,
  lists, tabular, figures, math, footnotes, citations, `\newcommand`, `\lipsum`). Unknown commands/environments
  produce a warning and are shown as plain text. Loops written in TeX (`\loop`) cannot be executed.

## Editors, build script and tests (0.5.0)

See `doc/EDITORS.md` for TeXmaker/MiKTeX recipes, latexmk and VS Code. The build script repeats passes until the data
is stable, reports errors/warnings per output and returns a non-zero exit code on errors
(`--engine`, `--max-passes`, `--clean`). A warning is issued when paper/margins/font differ from the expanded run
(geometry/fancyhdr). Regression tests: `texlua tests/run-tests.lua`.

## See the results

Each example (source in `examples/`) was built from a single `.tex` file. The three PDFs show
the same text; the page numbers always follow the expanded one.

| Example | Expanded PDF | Collapsed PDF | Marked PDF | Interactive HTML |
|---|---|---|---|---|
| Basic example | [expanded](examples/pdf/example.pdf) | [collapsed](examples/pdf/example-collapsed.pdf) | [marked](examples/pdf/example-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/example.html) |
| Tutorial cases | [expanded](examples/pdf/example-tutorial.pdf) | [collapsed](examples/pdf/example-tutorial-collapsed.pdf) | [marked](examples/pdf/example-tutorial-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/example-tutorial.html) |
| All labels configured | [expanded](examples/pdf/example-labels.pdf) | [collapsed](examples/pdf/example-labels-collapsed.pdf) | [marked](examples/pdf/example-labels-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/example-labels.html) |
| Irrationality of sqrt(2) | [expanded](examples/pdf/proof-sqrt2.pdf) | [collapsed](examples/pdf/proof-sqrt2-collapsed.pdf) | [marked](examples/pdf/proof-sqrt2-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/proof-sqrt2.html) |
| Infinitely many primes | [expanded](examples/pdf/proof-primes.pdf) | [collapsed](examples/pdf/proof-primes-collapsed.pdf) | [marked](examples/pdf/proof-primes-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/proof-primes.html) |
| Lagrange's theorem | [expanded](examples/pdf/proof-lagrange.pdf) | [collapsed](examples/pdf/proof-lagrange-collapsed.pdf) | [marked](examples/pdf/proof-lagrange-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/proof-lagrange.html) |
| The reals are uncountable | [expanded](examples/pdf/proof-cantor.pdf) | [collapsed](examples/pdf/proof-cantor-collapsed.pdf) | [marked](examples/pdf/proof-cantor-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/proof-cantor.html) |
| Cauchy-Schwarz inequality | [expanded](examples/pdf/proof-cauchy-schwarz.pdf) | [collapsed](examples/pdf/proof-cauchy-schwarz-collapsed.pdf) | [marked](examples/pdf/proof-cauchy-schwarz-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/proof-cauchy-schwarz.html) |
| Heine-Borel and the Intermediate Value Theorem | [expanded](examples/pdf/proof-heine-borel.pdf) | [collapsed](examples/pdf/proof-heine-borel-collapsed.pdf) | [marked](examples/pdf/proof-heine-borel-marked.pdf) | [open](https://vcs88.github.io/expandtex/examples/html/proof-heine-borel.html) |

The HTML pages are served by GitHub Pages. If a link does not open, Pages is not enabled yet for this
repository.

## Documentation

- [Tutorial (English)](doc/tutorial-en.md)
- [Tutorial (Português)](doc/tutorial-pt.md)
- [Editor recipes](doc/EDITORS.md)

## Related work

Other packages also keep long proofs out of the way. They solve a different problem:

| Package | What it does | Difference from ExpandTeX |
|---|---|---|
| [`apxproof`](https://ctan.org/pkg/apxproof) | Moves proofs written inline to an appendix; can repeat the theorem statements there. HTML through a LaTeXML binding. | The proof leaves its place and goes to the end of the same PDF. ExpandTeX keeps it in place and builds separate expanded, collapsed and marked PDFs with the same page numbering. |
| [`proof-at-the-end`](https://ctan.org/pkg/proof-at-the-end) | Moves proofs to an appendix, with categories to choose where each goes. | Same as above. |
| [`hideproofs`](https://ctan.org/pkg/hideproofs) | A `proof*` environment that hides the proof depending on the document mode (draft or final). | The proof is simply omitted, with a message. ExpandTeX replaces it with a label that tells where it is in the expanded PDF. |
| [`hideanswer`](https://ctan.org/pkg/hideanswer) | Generates documents with and without answers by toggling a switch. | Paper output only; no page references and no HTML. |
| LaTeXML, TeX4ht, lwarp | Convert a whole LaTeX document to HTML. | They do not know about collapsible parts. The ExpandTeX HTML converter does not run TeX (see the limits above). |

Use ExpandTeX when you want a short text and the complete text with the **same page numbers**, and
references from the short one to the pages of the full one, or an interactive HTML version with
sections that open and close. If you only need proofs moved to an appendix, `apxproof` or
`proof-at-the-end` may be simpler.

This comparison is based on each package's public description; it was not checked by running them.

## Repository

https://github.com/vcs88/expandtex

The package files are kept together in the repository root on purpose: the build script and the
HTML converter look for each other and for `expandtex.sty` / `expandtex.lua` in the same folder.
Do not move them into subfolders.

## License

Released under the LaTeX Project Public License, version 1.3c or later (see `LICENSE`).
Maintenance status: maintained. Current maintainer: vcs88. The `katex/` folder is KaTeX
(MIT license, see `katex/LICENSE`).

## Credits

Created by vcs88, with the design, code, tests and documentation developed in collaboration with
Claude (Anthropic), an AI assistant. The author reviewed and maintains the result.
