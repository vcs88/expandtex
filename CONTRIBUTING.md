# Contributing to ExpandTeX

Thanks for trying ExpandTeX. Bug reports, questions and suggestions are welcome.

## Questions and ideas

Use **Discussions** for questions ("how do I...?") and ideas. Use **Issues** for bugs.

## Reporting a bug

Please open an issue and include:

1. **Your setup:** operating system, TeX distribution (MiKTeX, TeX Live, MacTeX) and its version,
   and the output of `lualatex --version`.
2. **Which output is wrong:** expanded, collapsed or marked PDF, or the HTML.
3. **A minimal example:** the smallest `.tex` file that shows the problem. Remove everything that
   is not needed, and keep the `\usepackage[...]{expandtex}` line with your options.
4. **What you expected and what you got.**
5. **The log:** the relevant part of the `.log` file, or the message printed by
   `texlua expandtex-build.lua`.

For the HTML output, also say what the converter printed. It does not run TeX, so some macros
(loops, counters, conditionals) are not reproduced; the converter warns when it skips one.

## Suggesting a change

Describe the problem you want to solve before the solution. A small example of the input and of the
output you would like helps a lot.

## Code changes

Open an issue first to discuss larger changes. Before sending a pull request, run
`texlua tests/run-tests.lua`; it must end with `0 failed`. By contributing, you agree that your
contribution is released under the project license (LPPL 1.3c or later).

The package files are kept together in the repository root on purpose (the build script and the
HTML converter look for each other and for `expandtex.sty` in the same folder).
