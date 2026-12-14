#!/bin/sh
# usage: ./build.sh document   (same as: texlua expandtex-build.lua document)
# Thin wrapper: all the work (repeating passes until the data are stable,
# error reporting, exit code, HTML) is done by expandtex-build.lua.
exec texlua "$(dirname "$0")/expandtex-build.lua" "$@"
