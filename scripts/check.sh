#!/bin/sh
# Holds the sword skill to the compiler: every example builds and does what its
# first line says, the package's tests pass, and every form the skill says is
# refused is still refused with the message it quotes.
#
#   SHIELD  the compiler to check against (default: shield on the PATH)
#
# A first line of `// expect: N` is the exit status, `// expect-output: text`
# a line the program must print, `// build-only: why` a program that is only
# built (it would run until stopped). A refused program starts with
# `// refused: text`, part of the message it must fail with.
set -u

shield=${SHIELD:-shield}
here=$(cd "$(dirname "$0")/.." && pwd)
skill=$here/sword
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

pass=0
fail=0

for src in "$skill"/examples/*.sword; do
    name=$(basename "$src" .sword)
    if ! "$shield" "$src" -o "$tmp/$name" > "$tmp/$name.log" 2>&1; then
        echo "FAIL examples/$name.sword does not build:"
        sed 's/^/     /' "$tmp/$name.log"
        fail=$((fail + 1))
        continue
    fi
    first=$(head -1 "$src")
    case $first in
    "// build-only:"*)
        pass=$((pass + 1))
        continue
        ;;
    "// expect: "*)
        want=${first#// expect: }
        "$tmp/$name" > "$tmp/$name.out" 2>&1
        got=$?
        if [ "$got" = "$want" ]; then
            pass=$((pass + 1))
        else
            echo "FAIL examples/$name.sword exits $got, want $want"
            fail=$((fail + 1))
        fi
        ;;
    "// expect-output: "*)
        want=${first#// expect-output: }
        "$tmp/$name" > "$tmp/$name.out" 2>&1
        got=$?
        if [ "$got" = 0 ] && grep -qxF "$want" "$tmp/$name.out"; then
            pass=$((pass + 1))
        else
            echo "FAIL examples/$name.sword exits $got and prints:"
            sed 's/^/     /' "$tmp/$name.out"
            echo "     want a line: $want"
            fail=$((fail + 1))
        fi
        ;;
    *)
        echo "FAIL examples/$name.sword says nothing of what it should do"
        fail=$((fail + 1))
        ;;
    esac
done

for pkg in "$skill"/examples/*/; do
    pkg=${pkg%/}
    if "$shield" test "$pkg" > "$tmp/test.log" 2>&1; then
        pass=$((pass + 1))
    else
        echo "FAIL shield test examples/$(basename "$pkg"):"
        sed 's/^/     /' "$tmp/test.log"
        fail=$((fail + 1))
    fi
done

for src in "$skill"/refused/*.sword; do
    name=$(basename "$src")
    want=$(sed -n 's|^// refused: *||p' "$src" | head -1)
    if [ -z "$want" ]; then
        echo "FAIL refused/$name quotes no message"
        fail=$((fail + 1))
        continue
    fi
    if "$shield" "$src" -o "$tmp/refused" > "$tmp/refused.log" 2>&1; then
        echo "FAIL refused/$name builds"
        fail=$((fail + 1))
    elif grep -qF "$want" "$tmp/refused.log"; then
        pass=$((pass + 1))
    else
        echo "FAIL refused/$name is refused with something else:"
        sed 's/^/     /' "$tmp/refused.log"
        echo "     want: $want"
        fail=$((fail + 1))
    fi
done

echo "$pass passed, $fail failed against $("$shield" --version)"
[ "$fail" -eq 0 ]
