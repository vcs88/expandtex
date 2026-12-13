# ExpandTeX 0.5.0 Tutorial


## 1. What ExpandTeX is

ExpandTeX is a LaTeX package for dense scientific and mathematical texts. The details (proofs, long remarks, computations) live in expandable sections inside boxes, and page numbering always follows the fully expanded PDF.

From a single `.tex` file you get four products:

| Output | What it contains |
| --- | --- |
| Expanded PDF (`doc.pdf`) | The whole text, with all details open. It is the reference for page numbers. |
| Collapsed PDF (`doc-collapsed.pdf`) | Each detail becomes a label with the page range of the expanded PDF. |
| Marked PDF (`doc-marked.pdf`) | Mixed: each section keeps its own state (`open` or `closed`). |
| HTML (`doc.html`) | Interactive page with `<details>`, page markers, search and navigation. |

Everything in the package is in English: commands, keys, option values and printed messages. The texts printed in the PDFs exist in English, Spanish, French, German, Italian and Portuguese.

## 2. Installation

ExpandTeX needs no global installation: just copy the files into your document's folder. You need a TeX distribution with **LuaLaTeX** (MiKTeX, TeX Live or MacTeX). Python and Node are not required. The HTML converter and the build script run with `texlua`, which already comes with the distribution.

### Package files

| File | What it is for | Required |
| --- | --- | --- |
| `expandtex.sty` | The package | Yes |
| `expandtex.lua` | Pagination and frame drawing (stays next to the `.sty`) | Yes |
| `expandtex-build.lua`, `build.sh` | Script that runs the compilations in the right order | Recommended; required to generate the HTML |
| `expandtex-html*.lua`, `expandtex-html.css`, `expandtex-html.js` | HTML converter | HTML only |
| `katex/` | KaTeX 0.16.11 for the formulas in the HTML | HTML only |
| `example.tex`, `tests/` | Examples and tests | No |
| `EDITORS.md` | Recipes for TeXmaker, latexmk and VS Code | No |

### Step by step on Windows (MiKTeX + TeXmaker)

1. Install MiKTeX and TeXmaker.
   - In MiKTeX, keep automatic package installation turned on ("Always install missing packages").
2. Unzip `expandtex-0.5.0.zip` into a folder.
   - The root of the ZIP has the package, `README.md` and `example.tex`.
   - Example: `C:\texts\expandtex`.
3. Put your documents in that folder.
   - Or copy into each document's folder the files in the list "Which files must be in the folder of your `.tex`" (further below): 2 files to generate only the PDFs; 12 files and the `katex/` folder to generate the HTML as well.
4. Configure TeXmaker to compile with LuaLaTeX. TeXmaker uses PdfLaTeX by default.
   - Check the LuaLaTeX command:
     - Open the **Options** menu.
     - Click **Configure TeXmaker**.
     - Open the **Commands** tab.
     - Find the **LuaLaTeX** field.
     - This works: `lualatex -interaction=nonstopmode %.tex`
     - This also works: `lualatex -synctex=1 -interaction=nonstopmode %.tex` (`-synctex=1` turns on navigation between the text and the PDF).
     - If the field is empty, type one of the two lines.
   - Choose LuaLaTeX for quick build:
     - Still in **Configure TeXmaker**, open the **Quick Build** tab.
     - Select **LuaLaTeX + View PDF**.
     - If that option does not appear, select **User command**.
     - In the field next to it, type: `lualatex -interaction=nonstopmode %.tex`
     - Click **OK**.
   - To compile:
     - Menu **Tools → LuaLaTeX**, or
     - the selector next to the ▶ button on the toolbar, choosing **LuaLaTeX**.
   - To view the PDF:
     - Menu **Tools → View PDF**.
   - If "lualatex not found" appears:
     - Open the Command Prompt.
     - Type `lualatex --version`.
     - If it fails, MiKTeX is not on the PATH.
     - Reinstall MiKTeX for all users, or give the full path of `lualatex.exe` in the command field.
   - Menu names vary between TeXmaker versions and languages.
5. Test with the file `example.tex`.
   - It comes in the ZIP, together with the package files.
   - Open the file in TeXmaker.
   - Compile with LuaLaTeX twice (the first run records the pages, the second one uses them).
   - View the PDF in **Tools → View PDF** (file `example.pdf`).
   - Expected result: `example.pdf`, with 2 pages and no errors.
6. To generate the three PDFs and the HTML at once, create the ExpandTeX commands (next subsection).
   - Or run in the terminal: `texlua expandtex-build.lua example`.

### ExpandTeX commands in TeXmaker

**How quick build works (without these commands):**

- Each compilation produces **one** PDF.
- Which PDF comes out depends on the line `\usepackage[output=...]{expandtex}` in your `.tex`.
- The expanded PDF gets the file name; the other two get a suffix:
  - `output=expanded` produces `document.pdf`.
  - `output=collapsed` produces `document-collapsed.pdf`.
  - `output=marked` produces `document-marked.pdf`.
- So one PDF never overwrites another, and you do not need to copy or rename anything.

**How to produce the three PDFs with quick build only:**

1. In the `.tex`, write `output=expanded`.
2. Compile twice.
3. Change to `output=collapsed`.
4. Compile twice.
5. Change to `output=marked`.
6. Compile twice.

**Important rules:**

- Always compile the **expanded one first**.
- It records the pages in `document.expx`.
- The collapsed and marked PDFs use that file for page numbers.
- If you edit the text, compile the expanded PDF again before the others.
- If `document.expx` does not exist, the collapsed and marked PDFs come out with a warning explaining what to do.

**The commands below avoid all of that:**

- Each command runs the compilations in the right order.
- The expanded PDF is always generated first, even if you ask only for the collapsed or the marked one.
- They do not depend on the `output=` in the file.

To create the commands:

1. Open the **User** menu.
   - In the command, `%` is the file name without extension.
2. Click **User Commands**.
3. Click **Edit User Commands**.
4. For each row of the table, fill in the name and the command.
5. In the command, `%` is the file name without extension.

TeXmaker accepts only 5 user commands. Create these 5:

| No. | Name in the menu | Command |
| --- | --- | --- |
| 1 | ExpandTeX: all (3 PDFs + HTML) | `texlua "expandtex-build.lua" "%"` |
| 2 | ExpandTeX: collapsed PDF | `texlua "expandtex-build.lua" "%" collapsed` |
| 3 | ExpandTeX: marked PDF | `texlua "expandtex-build.lua" "%" marked` |
| 4 | ExpandTeX: HTML only (single file) | `texlua "expandtex-build.lua" "%" html` |
| 5 | ExpandTeX: HTML only (in a folder) | `texlua "expandtex-build.lua" "%" html --folder` |

Why these 5:

- Command 1 generates everything at once.
- Commands 2 and 3 generate one PDF each.
- Commands 4 and 5 generate only the HTML.
- The expanded PDF is always compiled first, even in commands 2, 3, 4 and 5.
- So `document.pdf` (expanded) comes out in all of them, and it needs no command of its own.
- For other combinations, run in the terminal, for example: `texlua expandtex-build.lua document collapsed marked`.

To run them:

1. Open the menu **User → User Commands**.
2. Choose the item you want.
3. The script prints one line per output, with passes, errors and ExpandTeX warnings.
4. If there is an error, look at the file `document.log`.

### Other editors

- **TeXstudio:** *Options → Configure → Commands → User Commands*, with the same command line (the file name is `?me`, depending on your version).
- **VS Code (LaTeX Workshop):** a tool `{ "name": "expandtex", "command": "texlua", "args": ["expandtex-build.lua", "%DOCFILE%"] }` and a recipe that uses it.
- **latexmk:** produces one output at a time, for example `latexmk -lualatex "\def\expxoutput{expanded}\input{doc}"`. The expanded PDF comes first and must be repeated after each edit; the build script does that by itself.

The file `EDITORS.md`, in the package, has the same recipes.

### Checking the installation

```
texlua tests/run-tests.lua
```

It compiles the test documents in `tests/_work` and checks pages, boxes, sections and HTML markers. The expected result ends with `92 checks, 0 failed`.

### Linux and macOS

Copy the files into the document's folder and run `texlua expandtex-build.lua document` or `./build.sh document`. Check the installation with `lualatex --version` and `texlua --version`.

**Which files must be in the folder of your `.tex`.**

To generate only the PDFs:

- `expandtex.sty`
- `expandtex.lua`

To generate the PDFs and the HTML, add:

- `expandtex-build.lua`
- `expandtex-html.lua`
- `expandtex-html-dom.lua`
- `expandtex-html-env.lua`
- `expandtex-html-pages.lua`
- `expandtex-html-render.lua`
- `expandtex-html-svg.lua`
- `expandtex-html-tex.lua`
- `expandtex-html.css`
- `expandtex-html.js`
- the `katex/` folder (formulas in the HTML)

Without the `katex/` folder, the HTML is still produced, but the formulas are not rendered, unless you use the `--cdn` option (the formulas are loaded from the internet when the page is opened).

### Permanent installation (optional)

To use the package in any document, copy `expandtex.sty` and `expandtex.lua` into a local TeX folder (in MiKTeX, a root defined in *Settings → Directories*, under `tex/latex/expandtex`) and update the file name database (*Refresh FNDB*). The build scripts and the converter are still called by the path where they are.

### Optional tools for HTML

Formulas and simple figures work with nothing extra. For TikZ/PDF figures or SVG formulas, the converter uses `latex` + `dvisvgm` or `pdflatex` + `pdftocairo`, which already come with common TeX distributions. Without them the HTML comes out with a warning and a placeholder in place of the figure.

## 3. Your first document

A minimal document needs three things: load the package, open a box (`expbox`) and mark an environment with `exptype`.

```latex
\documentclass{article}
\usepackage{amsthm,lipsum}
\usepackage[output=expanded]{expandtex}
\newtheorem{theorem}{Theorem}

\begin{document}
\begin{expbox}
  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{Full proof}, exptype]
    The cosets $gH$ partition $G$. \lipsum[1-5]
  \end{proof}
\end{expbox}
\end{document}
```

What happens:

1. The `expbox` draws a frame around the content, even across pages.
2. The statement of the theorem, without `exptype`, always appears.
3. The proof, with `exptype`, is an expandable section: in the expanded PDF it appears in full; in the collapsed one it becomes a label line with the title, the page range of the expanded PDF and an approximate count.

### Without and with the feature turned on

The document is the same. Only the `proof` line changes.

**Without the feature (ordinary environment):**

```latex
\begin{proof}
  The cosets $gH$ partition $G$. \lipsum[1-5]
\end{proof}
```

- The `proof` is normal text of the box.
- It appears in full, in any generated PDF.
- That is why the image below shows a single PDF: the result is the same in all three outputs.
- In the collapsed and marked PDFs, the box shows no label, because nothing is hidden in it.

![Without exptype: the proof appears in full in the PDF](img/en/image1.png)

**With the feature (`exptype`):**

```latex
\begin{proof}[{Full proof}, exptype]
  The cosets $gH$ partition $G$. \lipsum[1-5]
\end{proof}
```

- In the expanded PDF, the proof appears in full (2 pages in this example).
- In the collapsed PDF, it becomes one line: "Full proof: pages 1-2 of the expanded version (approx. 2 collapsed)".
- In the marked PDF, it is also collapsed, because it has no `state=open`.
- The box label, at the top and at the bottom, shows the pages of the expanded PDF.
- The label texts come out in English by default. To change them, see section 7.

**Complete code of the example** (the same for the three PDFs; only `output=` changes):

```latex
\documentclass{article}

\usepackage{amsthm,lipsum}
\usepackage[output=expanded]{expandtex}   % change to collapsed or marked

\newtheorem{theorem}{Theorem}

\begin{document}

\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{Full proof}, exptype]
    The cosets $gH$ partition $G$. \lipsum[1-5]
  \end{proof}

\end{expbox}

\end{document}
```

**Effect with `output=expanded`** (file `document.pdf`):

```latex
\usepackage[output=expanded]{expandtex}
```

![Expanded PDF: the proof appears in full inside the box](img/en/image2.png)

**Effect with `output=collapsed`** (file `document-collapsed.pdf`):

```latex
\usepackage[output=collapsed]{expandtex}
```

![Collapsed PDF: the proof becomes a label line](img/en/image3.png)

**Effect with `output=marked`** (file `document-marked.pdf`):

```latex
\usepackage[output=marked]{expandtex}
```

![Marked PDF: the proof, without state=open, stays collapsed](img/en/image4.png)

To see the effect of `state=open` in the marked PDF, change a single line of the complete code above.

Find this line (the one that opens the proof):

```latex
\begin{proof}[{Full proof}, exptype]
```

Replace that line with this one (only `, state=open` was added):

```latex
\begin{proof}[{Full proof}, exptype, state=open]
```

The rest of the code stays the same.

The marked PDF now shows the whole proof, while the collapsed one still shows the label.

### What `state` changes in each PDF

Changing `state` also produces results, but with two rules:

- `state` applies only to the section where it is written.
- It does not change the other sections or the rest of the document.
- What decides the final result is the type of PDF you asked to generate (`output=`).
- In other words: preference goes to the file type, and `state` only counts where the type allows it.

| PDF type (`output=`) | `state=open` | `state=closed` or no `state` |
| --- | --- | --- |
| `expanded` | Open (`state` is ignored) | Open (`state` is ignored) |
| `collapsed` | Closed, with a warning at compile time | Closed |
| `marked` | **Open** | Closed |

Summary:

- In the expanded PDF, everything appears open, whatever the `state`.
- In the collapsed PDF, everything appears closed, whatever the `state`.
- In the marked PDF, each section follows its own `state`.
- So `state` only makes a visual difference in the marked PDF (and in the HTML, which starts with the sections in the stated state).

### Compiling

Compile with **LuaLaTeX** twice (the first run records the pages in `doc.expx`; the second one uses that data). To get all the outputs at once:

```
texlua expandtex-build.lua document
```

The script repeats the passes until the data is stable and generates `document.pdf` (expanded), `document-collapsed.pdf`, `document-marked.pdf` and `document.html`.

The package file `example.tex` shows a complete working document; use it as a starting point.

## 4. Boxes, expandable sections and syntax

### Boxes

A **box** is a region with a frame. There are two ways to create one:

- **Explicit:** `\begin{expbox}[options] ... \end{expbox}`.
- **Automatic:** the package option `boxes={section,subsection}` turns every division of the given kind into a box (values: `chapter`, `section`, `subsection`, `subsubsection`). Titles in `\tableofcontents`, lists of figures/tables and the bibliography do not open a box.

**Explicit box:** you decide where the box starts and ends.

```latex
\begin{expbox}[color=blue!60!black, background=blue!5]

  \begin{theorem}
    Every group of prime order is cyclic.
  \end{theorem}

\end{expbox}
```

Result:

![Blue explicit box with a theorem](img/en/image5.png)

**Automatic box per section:** each `\section` becomes a box. The option goes in the preamble.

```latex
\usepackage[boxes={section}]{expandtex}
```

Result, with two sections in the document:

![Each section inside a box](img/en/image6.png)

**Automatic box on two levels:** sections and subsections become boxes, one inside the other.

```latex
\usepackage[boxes={section,subsection}]{expandtex}
```

Result, with a section that has a subsection:

![Section and subsection in nested boxes](img/en/image7.png)

What a box can contain:

- Text, formulas and environments (theorems, proofs, etc.).
- Other boxes, nested.
- Floating figures and tables.
- Commands such as `\clearpage`.
- Page breaks: the text simply continues on the next page.

**Nested boxes:** one box inside another.

```latex
\begin{expbox}

  Text of the outer box.

  \begin{expbox}[style=dashed]
    Text of the inner box, dashed.
  \end{expbox}

\end{expbox}
```

Result:

![Dashed box inside a box](img/en/image8.png)

### How to configure a box

Box options go in square brackets, right after `\begin{expbox}`.

Each option has the form `key=value`.

Separate options with commas.

You can use as many options as you want, in any order.

You can break the line inside the brackets to make it more readable.

Example with two options (frame color and background color):

```latex
\begin{expbox}[color=blue!60!black,
               background=blue!5]

  Text of the box.

\end{expbox}
```

Result:

![Box with a dark blue frame and a light blue background](img/en/image9.png)

Writing rules:

- Colors use xcolor syntax: `red`, `blue!60!black` (60% blue and 40% black), `blue!5` (5% blue and 95% white).
- Lengths take a unit: `pt`, `mm`, `cm`, `em`, or `\linewidth` (text width), as in `0.7\linewidth`.
- A value that contains a comma goes in braces: `key={value, with comma}`.
- On/off options can be written without a value: `border` is the same as `border=true`, and `hide-in-expanded` is the same as `hide-in-expanded=true`.

#### Rule 1: lengths need a unit

Options that measure a size (`padding`, `margin`, `thickness`, `width` and others) need the unit written right after the number, with no space. The most common units:

- `pt`: typographic point.
- `mm` and `cm`: millimeter and centimeter.
- `em`: width of the letter "M" in the current font.
- `\linewidth`: width of the text. Write the number before it: `0.7\linewidth` is 70% of the width.

In points:

```latex
\begin{expbox}[padding=12pt]
  Text of the box.
\end{expbox}
```

![Inner padding of 12pt](img/en/image10.png)

In millimeters (`5mm`) or in centimeters (`0.5cm`). Both are the same size and give the same result:

```latex
\begin{expbox}[padding=5mm]
  Text of the box.
\end{expbox}
```

![Inner padding of 5mm, equal to 0.5cm](img/en/image11.png)

In `em`, which follows the font size (here, one and a half times the width of "M"):

```latex
\begin{expbox}[padding=1.5em]
  Text of the box.
\end{expbox}
```

![Inner padding of 1.5em](img/en/image12.png)

As a fraction of the text width, with `\linewidth`:

```latex
\begin{expbox}[width=0.7\linewidth, align=center]
  Text of the box.
\end{expbox}
```

![Box with 70% of the text width, centered](img/en/image13.png)

**Common mistake:** forgetting the unit.

```latex
\begin{expbox}[padding=12]
```

LaTeX stops with the message `Illegal unit of measure (pt inserted)`. It assumes `pt` and goes on, but the compilation logs an error. The fix is to write `padding=12pt`.

#### Rule 2: a value that contains a comma goes in braces

The comma separates one option from the next. If the value itself contains a comma, the braces tell LaTeX that the comma belongs to the value. An example is a color defined by its red, green and blue parts (xcolor syntax, with proportions 2, 1 and 4):

```latex
\begin{expbox}[color={rgb:red,2;green,1;blue,4}, thickness=1.5pt]
  Text of the box.
\end{expbox}
```

![Frame with a color defined by rgb, with commas inside braces](img/en/image14.png)

**Common mistake:** forgetting the braces.

```latex
\begin{expbox}[color=rgb:red,2;green,1;blue,4]
```

LaTeX reads `2;green` and `1;blue` as if they were new options and answers `The key 'expandtex/box/2;green' is unknown`. The fix is to put the whole value in braces, as in the example above.

The title of an expandable section follows the same idea: `[{Full proof, step by step}, exptype]` (section 4, "Expandable sections").

#### Rule 3: on/off options can be written without a value

An option that only accepts `true` or `false` can be written with just its name. Writing the name alone is the same as `=true`. (The `border` option also accepts `yes` and `no`.)

To see the difference, we turn the frame off for all boxes in the preamble and turn it on again in two boxes, one with `border` and one with `border=true`:

```latex
% preamble
\expxconfig{border=false}

% document
\begin{expbox}
  Without option: no frame (the preamble has border=false).
\end{expbox}

\begin{expbox}[border]
  With [border]: frame.
\end{expbox}

\begin{expbox}[border=true]
  With [border=true]: identical to the previous one.
\end{expbox}
```

![No option: no frame. With border and with border=true: the same frame](img/en/image15.png)

The same goes for `hide-in-expanded`, which hides the frame only in the expanded PDF. Box B uses the name alone and box C uses `=true`. They look the same:

```latex
\begin{expbox}
  Box A: no option, frame everywhere.
\end{expbox}

\begin{expbox}[hide-in-expanded]
  Box B: [hide-in-expanded].
\end{expbox}

\begin{expbox}[hide-in-expanded=true]
  Box C: [hide-in-expanded=true].
\end{expbox}
```

![Boxes B and C have no frame in the expanded PDF and a frame in the collapsed and marked ones](img/en/image16.png)

To turn off an option that the preamble turned on, write the value: `border=false` or `hide-in-expanded=false`.

When a box crosses a page, you choose whether the frame stays open or closes and reopens on the next page. That choice is the `page-break` option, explained with examples in section 6.

### Expandable sections (`exptype`)

Any known environment accepts `exptype` in its optional argument list and becomes expandable:

```latex
\begin{proof}[{Full proof, step by step}, exptype, state=open]
  ...
\end{proof}
```

| Piece | Meaning |
| --- | --- |
| `{Full proof, step by step}` | Title in braces, always before the options; it may contain commas. |
| `exptype` | A bare word (no value) that makes the environment expandable. |
| `state=open` or `state=closed` | State in the marked PDF and in the HTML. Default: `closed`. Only valid together with `exptype`. |

Without `exptype`, the environment is ordinary and the content in brackets is treated as the normal LaTeX title (`\begin{theorem}[Lagrange]`).

### Examples: each part of `exptype` on its own

The examples use a box with a theorem and a proof. Each image shows the three PDFs side by side: expanded, collapsed and marked.

**Ordinary environment, without `exptype`:** it looks the same in the three PDFs. What comes in brackets is the normal LaTeX title.

```latex
\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

\end{expbox}
```

![Ordinary environment in the three PDFs](img/en/image17.png)

Without `exptype` nothing is hidden, so the box shows no label in the collapsed and marked PDFs and looks the same in the three PDFs.

The **box** label, at the top and bottom, only appears when something inside the box is hidden. The **section** line, as in "Proof: page 1 of the expanded version...", only exists with `exptype`. Both appear in the following images.

**Only `exptype`:** the proof becomes expandable. In the collapsed PDF it becomes a label line with the name of the environment ("Proof").

```latex
\begin{proof}[exptype]
  The cosets $gH$ partition $G$, and each has $|H|$ elements,
  so $|G|=[G:H]\,|H|$.
\end{proof}
```

![Proof with exptype](img/en/image18.png)

**`exptype` with a title in braces:** the title appears in the label of the collapsed section.

```latex
\begin{proof}[{Full proof}, exptype]
  ...
\end{proof}
```

![Proof with a title](img/en/image19.png)

**Title with a comma:** the braces protect the comma in the title.

```latex
\begin{proof}[{Full proof, step by step}, exptype]
  The cosets $gH$ partition $G$, and each has $|H|$ elements,
  so $|G|=[G:H]\,|H|$.
\end{proof}
```

![Title with a comma](img/en/image20.png)

**`state=open`:** the section appears open in the marked PDF. In the collapsed PDF it stays closed (with a warning at compile time).

```latex
\begin{proof}[{Full proof}, exptype, state=open]
  ...
\end{proof}
```

![Section with state=open](img/en/image21.png)

**`state=closed`:** it is the default, so the result is the same as the example without `state`.

```latex
\begin{proof}[{Full proof}, exptype, state=closed]
  ...
\end{proof}
```

![Section with state=closed](img/en/image22.png)

**Your own environment:** declare it in the preamble with `\expxenv{name}` so that it accepts `exptype`.

```latex
% Preamble
\theoremstyle{remark}
\newtheorem{justification}{Justification}
\expxenv{justification}

% In the document
\begin{expbox}
  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{justification}[{Same size}, exptype]
    Multiplying by $g$ is a bijection from $H$ onto $gH$.
  \end{justification}
\end{expbox}
```

![Own environment with exptype](img/en/image23.png)

### Examples: several parts together

**Ordinary text, one open section and one closed section in the same box:**

```latex
\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{First step}, exptype, state=open]
    The cosets $gH$ partition $G$.
  \end{proof}

  \begin{proof}[{Second step}, exptype]
    Each coset has $|H|$ elements, so $|G|=[G:H]\,|H|$.
  \end{proof}

\end{expbox}
```

![Three roles in a single box](img/en/image24.png)

**Two boxes, each with its own section:**

```latex
\begin{expbox}
  \begin{proof}[{First part}, exptype, state=open]
    This part starts open in the marked PDF.
  \end{proof}
\end{expbox}

\begin{expbox}
  \begin{proof}[{Second part}, exptype]
    This part starts closed.
  \end{proof}
  Plain text of the second box, always visible.
\end{expbox}
```

![Two boxes with different sections](img/en/image25.png)

### Syntax rules

Each violation produces an **error with correction instructions**:

| Error | Cause | Fix |
| --- | --- | --- |
| `outside a box` | `exptype` outside a box | Wrap the environment in `expbox` or use `boxes=` |
| `does not take a value` | `exptype=something` | Write just `exptype` |
| `"state" requires "exptype"` | `state=` without `exptype` | Add `exptype` |
| `Unknown option` | Unknown option | Use `exptype` or `state=`; the title goes in braces |
| `Invalid value ... state` | `state=maybe` | Use `open` or `closed` |
| `Environment ... not defined` | `\expxenv{name}` of a nonexistent environment | Define the environment first |

### Known environments

theorem, lemma, proposition, corollary, definition, remark, example, proof, claim, conjecture, notation, property, fact, observation, exercise, problem, solution, note, axiom, assumption, hypothesis. For any other, declare it in the preamble: `\expxenv{myenvironment}` (the environment must exist).

### The three roles, summarized

- **Box text outside `exptype`:** always appears, in all PDFs.
- **`exptype` section:** appears in full in the expanded PDF, as a label in the collapsed one, and according to `state` in the marked one.
- **Section with `state=open`:** in the collapsed PDF it is closed anyway (with a warning); `output=collapsed` closes everything.

### Examples of how boxes look

The example below has two boxes: one created by the section (`boxes={section}`) and one written by hand, dashed, red, with a pink background.

```latex
\documentclass{article}
\usepackage{amsthm}
\usepackage[output=expanded, boxes={section}]{expandtex}
\begin{document}

\section{Box created by the section}
Text of the section, inside an automatic box.
\begin{proof}[{Details of the section}, exptype]
Long details that only appear in the expanded PDF. Long details that only appear in the expanded PDF.
Long details that only appear in the expanded PDF. Long details that only appear in the expanded PDF.
\end{proof}

\begin{expbox}[style=dashed, color=red!60!black, background=red!5, padding=6pt]
Box written by hand, dashed, red, with a pink background.
\begin{proof}[{Order of an element}, exptype, state=open]
This part starts open.
\end{proof}
\begin{proof}[exptype]
This proof starts closed. This proof starts closed. This proof starts closed.
\end{proof}
\end{expbox}

\end{document}
```

How each PDF shows this document:

![Automatic box and dashed box in the expanded, collapsed and marked PDFs](img/en/image26.png)

**Expanded PDF:**

- Both boxes appear with their frames.
- All `exptype` sections appear open.
- There are no page labels.

**Collapsed PDF:**

- Each `exptype` section becomes an italic label line, for example "Details of the section: page 1 of the expanded version (approx. 1 collapsed)".
- The proof with `state=open` is also closed (the package warns at compile time).
- Each box gets a label at the top and at the bottom, on the right: "Page 1 of the expanded version (approx. 1 collapsed)".

**Marked PDF:**

- The proof with `state=open` appears open.
- The proof without a state and the details of the section stay closed.
- The box label also shows the closed ranges: "(approx. 1 collapsed; closed: 1)".

**Boxes inside boxes:**

- An `expbox` can contain another `expbox`.
- Each one has its own frame, color and label.
- Each box uses one LaTeX list level (total limit of 6).
- When a box crosses a page, you choose whether the frame stays open or closes and reopens (see `page-break`, section 6).

## 5. Package options and languages

Options go in `\usepackage[...]{expandtex}`:

| Option | Values | Default | Effect |
| --- | --- | --- | --- |
| `output` | `expanded`, `collapsed`, `marked` | `expanded` | Which PDF this compilation produces |
| `boxes` | list of `chapter`, `section`, `subsection`, `subsubsection` | none | Creates automatic boxes in those divisions |
| `hide-boxes` | `true`, `false` | `false` | Hides the frames (the content stays) |
| `language` | `auto` or any TeX language (`german`, `fr`, `portuguese`...) | `auto` | Language of the printed texts |
| `pdf-suffix` | `true`, `false` | `true` | `true`: the collapsed and marked PDFs get a suffix (`document-collapsed.pdf`); `false`: all use `document.pdf` |

Example: `\usepackage[output=marked, boxes={section,subsection}, language=es]{expandtex}`.

### Choosing the output without editing the file

The value of `output` can come from the command line, which lets you generate the three PDFs from the same `.tex`:

```
lualatex "\def\expxoutput{collapsed}\input{document}"
```

The script `expandtex-build.lua` does this for you. **Always compile the expanded PDF first**: it records `document.expx` and `document.expxp`, which the others use to know the page ranges.

### The three outputs

- **expanded:** everything open; it defines the reference page numbering.
- **collapsed:** each `exptype` becomes a label; all `state=open` are closed (with a warning).
- **marked:** each section follows its own `state`; the boxes show, besides the range, the ranges of the closed sections.

The page number printed in the three PDFs is always the one from the expanded PDF; that is why headers, indexes and references point to the same place in all three.

### Languages

`language=auto` follows `babel` or `polyglossia`. Without them, it uses English. `language=` also accepts any TeX language name or code (`german`, `ngerman`, `fr`, `portuguese`, `dutch`...). The ready-made texts exist in **en, es, fr, de, it, pt**. Any other language is accepted, but it uses the English texts and emits a warning; to translate them, use `\expxtext`, `\expxenvname` and `\expxpagemark` (section 7). Errors and warnings are always in English. The HTML interface follows the same rule (`--lang=xx`).

### Other engines (pdfLaTeX, XeLaTeX)

The package works in compatibility mode: it warns and generates everything expanded, without frames. The collapsed and marked PDFs and the HTML require LuaLaTeX.

## 6. Visual configuration of boxes

Configure in the preamble with `\expxconfig{key=value, ...}` (it applies to the whole document) or inside a box with `\begin{expbox}[key=value, ...]` (it applies only to that box). **The most specific rule wins.**

| Key | Values | Default | Effect |
| --- | --- | --- | --- |
| `border` | `true`, `false` | `true` | Turns the border on or off |
| `thickness` | length |  | Line thickness |
| `color` | xcolor expression (`blue!60!black`) |  | Frame color |
| `background` | xcolor expression |  | Background color |
| `style` | `solid`, `dashed` | `solid` | Continuous or dashed line |
| `page-break` | `open`, `closed` | `open` | Frame open (sides only) or closed on each page when the box crosses a page |
| `padding` | length |  | Inner padding on the four sides |
| `padding-left`, `padding-right`, `padding-top`, `padding-bottom` | length |  | Inner padding per side |
| `par-indent` | length |  | First-line indent of the paragraphs |
| `margin` | length |  | Outer margin of the box |
| `width` | length (`0.9\linewidth`) |  | Width of the box |
| `align` | `left`, `center`, `right` | `left` | Position of the box when it is narrower than the text |
| `spacing` | length (minimum 6pt) |  | Vertical space before and after |
| `label-align` | `left`, `center`, `right` | `right` | Alignment of the box label |
| `label-style` | font commands | `\footnotesize` | Style of the box label |
| `detail-label-align` | `left`, `center`, `right` | `left` | Alignment of the collapsed-section label |
| `detail-label-style` | font commands | `\footnotesize\itshape` | Style of the collapsed-section label |
| `hide-in-expanded` | `true`, `false` | `false` | Hides the frame only in the expanded PDF |

### Examples: each option on its own

Each example changes a single option. The image comes right below the code.

**No border** (`border=false`):

```latex
\begin{expbox}[border=false]
  Text of the box.
\end{expbox}
```

![Box without a border](img/en/image27.png)

**Thicker line** (`thickness`):

```latex
\begin{expbox}[thickness=2pt]
  Text of the box.
\end{expbox}
```

![2pt line](img/en/image28.png)

**Frame color** (`color`):

```latex
\begin{expbox}[color=red!70!black]
  Text of the box.
\end{expbox}
```

![Red frame](img/en/image29.png)

**Background color** (`background`):

```latex
\begin{expbox}[background=yellow!25]
  Text of the box.
\end{expbox}
```

![Yellow background](img/en/image30.png)

**Dashed line** (`style`):

```latex
\begin{expbox}[style=dashed]
  Text of the box.
\end{expbox}
```

![Dashed frame](img/en/image31.png)

**Inner padding on the four sides** (`padding`):

```latex
\begin{expbox}[padding=12pt]
  Text of the box.
\end{expbox}
```

![12pt inner padding](img/en/image32.png)

**Different inner padding on each side** (`padding-left`, `padding-right`, `padding-top`, `padding-bottom`):

```latex
\begin{expbox}[padding-left=30pt,
               padding-right=6pt,
               padding-top=14pt,
               padding-bottom=2pt]
  Text of the box.
\end{expbox}
```

![Different padding on each side](img/en/image33.png)

**No indent at the start of paragraphs** (`par-indent`):

```latex
\begin{expbox}[par-indent=0pt]
  First paragraph of the box.

  Second paragraph of the box.
\end{expbox}
```

![Paragraphs without indent](img/en/image34.png)

**Box set away from the margins** (`margin`):

```latex
\begin{expbox}[margin=24pt]
  Text of the box.
\end{expbox}
```

![Box with a 24pt margin](img/en/image35.png)

**Narrower box** (`width`):

```latex
\begin{expbox}[width=0.7\linewidth]
  Text of the box.
\end{expbox}
```

![Box with 70% of the width](img/en/image36.png)

**Narrow box, centered** (`align=center`):

```latex
\begin{expbox}[width=0.7\linewidth, align=center]
  Text of the box.
\end{expbox}
```

![Centered box](img/en/image37.png)

**Narrow box on the right** (`align=right`):

```latex
\begin{expbox}[width=0.7\linewidth, align=right]
  Text of the box.
\end{expbox}
```

![Box on the right](img/en/image38.png)

**More space before and after the box** (`spacing`). First, without the option:

```latex
Text before the box.

\begin{expbox}
  Text of the box.
\end{expbox}

Text after the box.
```

![Default spacing](img/en/image39.png)

Now with `spacing=30pt` on the box:

```latex
Text before the box.

\begin{expbox}[spacing=30pt]
  Text of the box.
\end{expbox}

Text after the box.
```

![30pt spacing](img/en/image40.png)

**Frame when crossing a page** (`page-break`). When the content of a box does not fit on the page, the box continues on the next page. The option chooses what the frame does at that break:

| Value | What happens at the break |
| --- | --- |
| `open` (default) | The frame stays open: no bottom border on the page that ends and no top border on the page that continues. Only the sides continue. |
| `closed` | The frame closes at the end of the page and opens again at the start of the next one: each page has a complete box, with the four borders. |

It applies to all boxes (in the preamble) or to just one:

```latex
% All boxes in the document
\expxconfig{page-break=closed}

% Only this box
\begin{expbox}[page-break=closed]
  ...
\end{expbox}
```

Example with `page-break=open` (the default), in a box with long text. Page 1 has no bottom border and page 2 has no top border:

```latex
\begin{expbox}[page-break=open, background=yellow!20]
  \lipsum[1-3]
\end{expbox}
```

![Box with an open frame when crossing the page](img/en/image41.png)

The same text with `page-break=closed`. Each page shows the closed box:

```latex
\begin{expbox}[page-break=closed, background=yellow!20]
  \lipsum[1-3]
\end{expbox}
```

![Box with a closed frame when crossing the page](img/en/image42.png)

If the box fits entirely on the page, both options give the same result. `page-break` only changes how the frame is drawn: the text, the page numbering and the content of the PDFs stay the same.

**Hide the frame in the expanded PDF** (`hide-in-expanded`):

```latex
\begin{expbox}[hide-in-expanded]
  Text of the box.
\end{expbox}
```

![Frame hidden in the expanded PDF](img/en/image43.png)

The next three examples change the labels, which appear in the collapsed PDF. First, the default label:

```latex
\begin{expbox}
  \begin{theorem}Statement.\end{theorem}
  \begin{proof}[{Full proof}, exptype]
    ...
  \end{proof}
\end{expbox}
```

![Default labels in the collapsed PDF](img/en/image44.png)

**Box label on the left and in bold** (`label-align`, `label-style`), in the same document:

```latex
\begin{expbox}[label-align=left,
               label-style=\small\bfseries]
  ...
\end{expbox}
```

![Configured box label](img/en/image45.png)

**Collapsed-section label on the right and in bold** (`detail-label-align`, `detail-label-style`):

```latex
\begin{expbox}[detail-label-align=right,
               detail-label-style=\scriptsize\bfseries]
  ...
\end{expbox}
```

![Configured section label](img/en/image46.png)

### Examples: several options together

Options combine freely, separated by commas. Each example shows the result right after it.

**Blue frame, light background, thicker line and inner padding:**

```latex
\begin{expbox}[color=blue!60!black,
               background=blue!5,
               thickness=1.2pt,
               padding=8pt]
  Text of the box.
\end{expbox}
```

![Combination: color, background, thickness and padding](img/en/image47.png)

**Dashed, red, narrower and centered box:**

```latex
\begin{expbox}[style=dashed,
               color=red!60!black,
               background=red!3,
               width=0.8\linewidth,
               align=center]
  Text of the box.
\end{expbox}
```

![Combination: dashed, red and centered](img/en/image48.png)

**No border, only a gray background and inner padding:**

```latex
\begin{expbox}[border=false,
               background=gray!15,
               padding=8pt]
  Text of the box.
\end{expbox}
```

![Combination: no border, gray background](img/en/image49.png)

**Configuration in the preamble for all boxes, with one box that changes just one option:**

```latex
% In the preamble (applies to all boxes)
\expxconfig{color=blue!60!black,
            background=blue!4,
            padding=5pt}

% This box uses the preamble configuration
\begin{expbox}
  Text of the box.
\end{expbox}

% This box uses the same configuration and changes only the line style
\begin{expbox}[style=dashed]
  Second box: same configuration, but dashed.
\end{expbox}
```

![Two boxes with the preamble configuration](img/en/image50.png)

**All labels configured together** (in the collapsed PDF):

```latex
\begin{expbox}[label-align=left,
               label-style=\small\bfseries,
               detail-label-align=right,
               detail-label-style=\scriptsize\bfseries]
  ...
\end{expbox}
```

![All labels configured](img/en/image51.png)

Tips:

- Setting `spacing` below 6pt gives a warning and the minimum is used.
- Nested boxes count as LaTeX list levels (limit of 6 levels in total).
- `hide-boxes` (a package option) removes the frames without touching the text, which is useful for the final print version.

## 7. Labels, texts and references

There are two kinds of label:

- **Box label:** printed at the top and at the bottom of the box, with the range of expanded pages and the approximate number of collapsed pages. It only appears when something inside the box is hidden in that PDF.
- **Section label:** printed in place of a collapsed `exptype` section, with title, page range and approximate count.

The "approx." count is calculated as (last page − first page + 1) and is only an estimate.

### Changing the texts: `\expxtext{name}{template}`

In the template, `#1`, `#2` and `#3` are filled in by the package:

| Name | Used in | `#1` | `#2` | `#3` |
| --- | --- | --- | --- | --- |
| `boxlabel` / `boxlabel1` | Box label (several pages / one page) | page range | collapsed pages (approx.) | not used |
| `boxlabelm` / `boxlabelm1` | Box label in the marked PDF | page range | collapsed pages (approx.) | closed ranges |
| `detlabel` / `detlabel1` | Section label | title | page range | collapsed pages (approx.) |
| `ref` | `\expxref{key}` | page | item number |  |
| `backref` | Prefix of the "cited on" list in the bibliography |  |  |  |
| `pagemark` | Page marker in the HTML | page |  |  |

Shortcuts: `\expxboxlabel`, `\expxmarkedboxlabel`, `\expxreftext`, `\expxpagemark`.

```latex
\expxtext{detlabel}{#1: pp.~#2 (approx.~#3)}   % title, range, count
\expxtext{boxlabel}{Expanded: pp.~#1 — collapsed: ~#2 p.}
\expxpagemark{p.~#1}
```

If you define only the plural (`boxlabel`), the singular (`boxlabel1`) uses the same template.

### Name of a section without a title

`\expxenvname{proof}{Proof}` defines the name shown in the label when the collapsed section has no title in braces.

**Priority of the label text:** title in braces, then your definition in the preamble, then the default text of the language.

### References to pages of the expanded PDF

`\expxref{key}` is a `\ref` that knows whether its target is hidden. Use it when the text points to something that may be inside a collapsed section. The `\label{key}` must be on a numbered item (an equation or a theorem, for example), not on the `proof` itself, which has no number.

What `\expxref` (or `\xref`) prints in each case:

- Target visible in the PDF: the normal `\ref`, that is, the number of the item.
- Target inside a hidden section (collapsed, or closed in the marked PDF): the `ref` text, which carries the item number and its page in the expanded PDF.
- Expanded PDF: always the normal `\ref`, because nothing is hidden.

When the target is hidden, `\expxref` prints the `ref` text, which is a template. In the English language, the default template has the form "\<number> of the expanded document, p. \<page>"; for example, "3 of the expanded document, p. 5".

**How to write the reference.** You write the noun before the command, and `\expxref` completes the rest. Example:

```latex
See equation~\xref{eq:index}.
```

Result:

- Visible target, or expanded PDF: "See equation 3."
- Hidden target: "See equation 3 of the expanded document, p. 5."

The noun is free: `theorem~\xref{thm:a}`, `lemma~\xref{lem:b}`, `Section~\xref{sec:c}`.

**How to change the text.** Use `\expxtext{ref}{...}` in the preamble. In the template, `#1` is the page in the expanded PDF and `#2` is the item number. Example:

```latex
\expxtext{ref}{#2 (see p.~#1 of the expanded document)}
```

With this template, the same `equation~\xref{eq:index}` becomes:

- Visible target, or expanded PDF: "equation 3".
- Hidden target: "equation 3 (see p. 5 of the expanded document)".

**Shortcut.** So you do not have to type `\expxref` in full, the package defines a short name, which by default is `\xref`. It is the same command with another name.

You choose the name with the `ref-alias` option, written without the backslash. Examples:

```latex
\usepackage[ref-alias=eref]{expandtex}
```

With this option, the shortcut becomes `\eref{key}`, and `\xref` no longer exists.

```latex
\usepackage[ref-alias=none]{expandtex}
```

With `none`, there is no shortcut, and only `\expxref` works.

If the chosen name is already defined (by another package or by you), ExpandTeX warns at compile time and does not redefine it. In that case, choose another name in `ref-alias` or use `\expxref`.

### Examples: each text on its own

The examples use this box, with a theorem and an expandable proof:

```latex
\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{Full proof}, exptype]
    The cosets $gH$ partition $G$, and each has $|H|$ elements,
    so $|G|=[G:H]\,|H|$.
  \end{proof}

\end{expbox}
```

**Default texts**, with no configuration. The labels exist in the collapsed and marked PDFs:

![Default labels in the collapsed and marked PDFs](img/en/image52.png)

**Box label** (`boxlabel`): `#1` is the page range and `#2` is the approximate count of collapsed pages. It applies to the collapsed PDF.

```latex
\expxtext{boxlabel}{Expanded: pages #1 (about #2 collapsed)}
```

![Changed box label](img/en/image53.png)

**Box label in the marked PDF** (`boxlabelm`): `#3` is the closed ranges.

```latex
\expxtext{boxlabelm}{Marked: pages #1 (about #2 collapsed; closed: #3)}
```

![Box label in the marked PDF](img/en/image54.png)

**Collapsed-section label** (`detlabel`): `#1` is the title, `#2` the range and `#3` the count.

```latex
\expxtext{detlabel}{#1 --- expanded pages #2 (about #3 collapsed)}
```

![Changed section label](img/en/image55.png)

**Name of a section without a title** (`\expxenvname`). First, a proof without a title in braces and without the definition. The label uses the default name of the language:

```latex
\begin{proof}[exptype]
  ...
\end{proof}
```

![Default name of the environment](img/en/image56.png)

Now with the name defined in the preamble:

```latex
\expxenvname{proof}{Demonstration}
```

![Defined environment name](img/en/image57.png)

**Priority:** if the section has a title in braces, it wins over the definition of `\expxenvname`. Here the title `{Full proof}` still appears:

```latex
\expxenvname{proof}{Demonstration}

\begin{proof}[{Full proof}, exptype]
  ...
\end{proof}
```

![Title in braces wins over the defined name](img/en/image58.png)

**Reference to an item of the expanded PDF** (`\expxref` or `\xref`): if the target is in a collapsed section, the `ref` text is printed, with the item number inside it. If the target is visible, only the normal number from `\ref` appears.

```latex
\begin{expbox}
  \begin{proof}[{Counting cosets}, exptype]
    The number of cosets of $H$ in $G$ is
    \begin{equation}\label{eq:index}
      [G:H]=\frac{|G|}{|H|}.
    \end{equation}
  \end{proof}
\end{expbox}

See equation~\xref{eq:index}.
```

![xref with the default text](img/en/image59.png)

Changing the `ref` text (`#1` is the page, `#2` is the item number):

```latex
\expxtext{ref}{#2 (full text, p.~#1)}
```

![xref with a changed text](img/en/image60.png)

**Citations and bibliography.** With the `backref` package (or `hyperref` with `pagebackref=true`), the "cited on" list of the bibliography, in the collapsed and marked PDFs, uses the pages of the expanded PDF. It is preceded by the `backref` text, which in the English language is "in the expanded document, p. ". To change it, use `\expxtext{backref}{...}`. It was tested only with `backref` and BibTeX; `biblatex` was not tested.

**Page marker in the HTML** (`pagemark`): `\expxtext{pagemark}{p.~#1}` changes the text of the page marker in the HTML output. It does not appear in the PDFs, so there is no PDF image for this one.

### Examples: several texts together

All texts configured at the same time, with a proof without a title (in the collapsed and marked PDFs):

```latex
\expxtext{boxlabel}{Expanded: pages #1 (about #2 collapsed)}
\expxtext{boxlabelm}{Marked: pages #1 (about #2 collapsed; closed: #3)}
\expxtext{detlabel}{#1 --- expanded pages #2 (about #3 collapsed)}
\expxenvname{proof}{Demonstration}
```

![All texts configured together](img/en/image61.png)

## 8. Generating the PDFs and the HTML

### Build script

```
texlua expandtex-build.lua document                       % the three PDFs + HTML
texlua expandtex-build.lua document collapsed             % only the collapsed one
texlua expandtex-build.lua document expanded marked       % a selection
texlua expandtex-build.lua document html --folder         % only the HTML, in folder mode
texlua expandtex-build.lua document --clean               % removes auxiliary files
```

(Without the `.tex` extension.) On Linux and macOS there is also `./build.sh document`.

| Option | Effect |
| --- | --- |
| `expanded`, `collapsed`, `marked`, `html` | Targets; with no target, it generates all of them |
| `--engine=lualatex` | Engine used in the compilations |
| `--max-passes=5` | Maximum number of passes per output |
| `--clean` | Deletes `.aux/.log/.toc/.out/.bbl/.blg/.pdf` (keeps `.expx` and `.expxp`) |
| `--single`, `--folder`, `--cdn`, `--math=`, `--svg=` | Passed on to the HTML converter (section 9) |

The script repeats the passes until `.aux` and `.expx` stabilize (like latexmk), prints one line per output with passes, errors and ExpandTeX warnings, and returns a nonzero exit code if there is a LaTeX error.

### Outputs and data files

| File | Content |
| --- | --- |
| `doc.pdf` (expanded), `doc-collapsed.pdf`, `doc-marked.pdf` | The three PDFs |
| `doc.html` | The interactive version |
| `doc.expx`, `doc.expxp` | Pagination and style data recorded by the expanded compilation. Do not delete them between compilations. |

### Manual compilation (without the script)

1. Compile with `output=expanded` twice.
2. Compile with `output=collapsed` (or `marked`) twice, using `\def\expxoutput{collapsed}` on the command line or changing the option.
3. After **any** edit of the text, repeat from step 1.

### Margins, paper and font

Numbering follows the expanded PDF, so **paper, margins and font size must be identical in the three compilations**. Define them in the preamble without making them depend on `\expxoutput`. The package records these measures (including `\headheight`, `\headsep`, `\footskip`, which covers `geometry` and `fancyhdr`) and warns "The page layout differs from the expanded PDF" if they change. With `fancyhdr`, `\thepage` shows the page of the expanded PDF in all outputs.

## 9. Interactive HTML output

`expandtex-build.lua` already generates `document.html`. To run only the converter (after compiling the expanded PDF, which records `document.expx` and `document.expxp`):

```
texlua expandtex-html.lua document [--single|--folder|--cdn] [--math=katex|mathjax|svg] [--svg=auto|force|off] [--lang=xx] [--out=file] [--no-markers] [--verbose]
```

### What you get

- **Sections:** each expandable section becomes a `<details>`; each box becomes a `<section>` with a frame. The box label (pages and approximate count) updates as you open and close sections.
- **Page markers:** the breaks of the expanded PDF are always visible (a dash at the break point and `p. N` in the margin; a superscript on narrow screens). Inside a paragraph, the point is found by the first words of the PDF page, usually with an error of a few words.
- **Math:** KaTeX (bundled in `katex/`). With `--math=svg`, all formulas become SVG made by TeX itself.
- **Navigation:** references open the target section and a "back to where you were" button returns to the exact position; "of the expanded document, p. X" notes next to references to closed sections; search (`/` key, Enter and Shift+Enter, opens sections with results); go to page; expand/collapse all; table of contents.
- **Accessibility:** skip link, navigation landmarks, live region for screen readers, dark mode; narrow screens stack the boxes.

The title of a section shows the hint "(click to collapse/expand)": clicking the title (summary) of an open section closes it, and clicking the text inside it does not close it.

### Output modes

| Option | Result |
| --- | --- |
| `--single` (default) | A standalone file (about 1 MB, with the KaTeX fonts) |
| `--folder` | HTML page + `name-files/` folder with the resources |
| `--cdn` | Small file; KaTeX comes from a CDN (needs internet) |

### Formulas and figures

| Option | Values | Effect |
| --- | --- | --- |
| `--math=` | `katex` (default), `mathjax` (CDN), `svg` | How to render formulas |
| `--svg=` | `auto` (default), `force`, `off` | Figures (TikZ, PDF) as SVG: only when needed, always or never |

SVG needs `latex` + `dvisvgm` or `pdflatex` + `pdftocairo`; without them a placeholder and a warning appear. The SVGs are cached in the `expandtex-svg-cache` folder.

### What the converter understands

The converter reads the LaTeX source itself and supports the common subset: divisions, theorems, lists, `tabular`, figures, math, footnotes, citations, `\newcommand` and `\lipsum`. Unknown commands or environments produce a warning and appear as plain text. Loops written in TeX (such as `\loop`) are not executed. If one of your macros uses loops, counters or conditionals (\\loop, \\repeat, \\advance, \\ifnum, \\foreach, \\whiledo, \\setcounter, \\arabic, \\ifx, \\iftrue, \\ifdefined, \\ifthenelse, \\IfBooleanTF, \\csname, \\expandafter and similar), the converter warns with the macro name and leaves its text out: the HTML will not have that content, but the PDFs are not affected. Write such macros without loops, or write the text directly.

### Opening the file

Open the `.html` in any modern browser. In `--folder` mode, keep the folder next to the page.

## 10. Limits and common problems

### Known limits

- Single column only.
- The frame is decoration: it does not follow content wider than the box.
- On the last page of a box that is still open, the sides run down to the end of the page body.
- Floats at the top of a page overlap the frame.
- Each box uses one LaTeX list level (limit of 6).
- With pdfLaTeX/XeLaTeX there are no frames and no collapsed/marked PDFs.
- The HTML converter does not execute loops written in TeX or macros with counters and conditionals; in those cases it warns with the macro name and omits its text. Check the warnings.

### Common problems

| Symptom | Cause | Solution |
| --- | --- | --- |
| Labels without page ranges, or a missing-data warning | The expanded PDF has not been compiled yet | Compile the expanded PDF (twice) first |
| Stale-data warning | The text changed after the expanded PDF | Recompile the expanded PDF and then the others |
| "The page layout differs from the expanded PDF" | Paper, margins or font differ between the compilations | Set the same layout, without depending on `\expxoutput` |
| Error: `exptype` outside a box | `exptype` environment without `expbox` | Wrap it in `expbox` or use `boxes=` |
| Warning: `state=open` closed | Compiling with `output=collapsed` | Expected; use `output=marked` to see the open sections |
| Error "accepts only a fixed set of choices" | Invalid value in `language`, `output` or another option | Check the values in the table in section 5 (`language` accepts any language, but one without a translation emits a warning and uses English) |
| HTML without the TikZ figure | `dvisvgm` or `pdftocairo` is missing | Install the tool or use `--svg=off` and accept the placeholder |
| The PDF shows no frames | Compiled with pdfLaTeX/XeLaTeX | Use LuaLaTeX |
| Error page when clicking in the HTML preview | Some previews restrict the browser | Open the `.html` file in a normal browser |

### Quick checklist

1. Copy the package files into the document's folder.
2. Use `\usepackage[...]{expandtex}` with LuaLaTeX.
3. Open an `expbox` (or use `boxes=`) and mark the details with `[{Title}, exptype]`.
4. Run `texlua expandtex-build.lua document`.
5. Check the three PDFs and the HTML; adjust `\expxconfig` and the texts with `\expxtext`.

---

*Credits: ExpandTeX is by vcs88, with the design, code, tests and documentation developed in collaboration with Claude (Anthropic), an AI assistant. Repository: https://github.com/vcs88/expandtex*
