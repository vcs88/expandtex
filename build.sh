#!/bin/sh
# usage: ./build.sh example   -> builds example.pdf (expanded), example-collapsed.pdf, example-marked.pdf and example.html
d="$1"
for m in expanded collapsed marked; do
  for i in 1 2; do lualatex -interaction=nonstopmode "\def\expxoutput{$m}\input{$d}" >/tmp/build_$m.log 2>&1; done
  if [ "$m" = expanded ]; then out="$d.pdf"; else out="$d-$m.pdf"; fi
  echo "$m: $(pdfinfo "$out" | awk '/Pages/{print $2}') pages; errors: $(grep -c '^!' /tmp/build_$m.log)  -> $out"
done

texlua "$(dirname "$0")/expandtex-html.lua" "$d" && echo "html: $d.html"
