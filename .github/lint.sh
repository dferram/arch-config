#!/usr/bin/env bash
# Syntax of every script, Lua and QML file in the repo. Lists all failures before failing.
cd "$(git -c safe.directory='*' rev-parse --show-toplevel)" || exit 1

# /usr/bin/qmllint can be the Qt 5 one, which accepts almost anything
QMLLINT=/usr/lib/qt6/bin/qmllint
failed=0

check() {
    local file="$1" output
    shift
    if ! output=$("$@" "$file" 2>&1); then
        failed=1
        echo "FAIL $file"
        grep -v '^Warning' <<< "$output" | tail -15
    fi
}

while IFS= read -r file; do
    [ -e "$file" ] || [ -L "$file" ] || continue
    if [ -L "$file" ] && [ ! -e "$file" ]; then
        failed=1
        echo "FAIL $file (broken symlink)"
        continue
    fi
    case "$file" in
        *.qml) check "$file" "$QMLLINT" ;;
        *.lua) check "$file" luac -p ;;
        *.py) check "$file" python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' ;;
        *.json) check "$file" python3 -c 'import json, sys; json.load(open(sys.argv[1], encoding="utf-8"))' ;;
        *)
            shebang="$(head -c 64 "$file" | tr -d '\0' | head -n 1)"
            case "$shebang" in
                '#!'*python*) check "$file" python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' ;;
                '#!/bin/sh'|'#!/bin/sh '*|'#!/usr/bin/env sh'|'#!/usr/bin/env sh '*)
                    check "$file" sh -n
                    if command -v shellcheck >/dev/null; then check "$file" shellcheck --severity=error; fi
                    ;;
                '#!'*sh*)
                    check "$file" bash -n
                    if command -v shellcheck >/dev/null; then check "$file" shellcheck --severity=error; fi
                    ;;
            esac
            ;;
    esac
done < <(git -c safe.directory='*' ls-files --cached --others --exclude-standard)

[ "$failed" -eq 0 ] && echo "All files passed"
exit "$failed"
