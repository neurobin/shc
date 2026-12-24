#!/bin/bash
# Verify warnings without relying on the host's ARG_MAX or running a compiler
# on an oversized script. The driver calls the production read_script().
set -efu
testdir=$(cd "$(dirname "$0")" && pwd)
tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT

build_driver() {
    # Split compiler commands and flags like make, with globbing disabled.
    # shellcheck disable=SC2086
    ${CC:-cc} ${CPPFLAGS:-} ${CFLAGS:-} "$@" "$testdir/arg-max.c" \
        ${LDFLAGS:-} -o "$tmpd/arg-max"
}

build_driver
printf '%0100d' 0 >"$tmpd/script"
checks=0
for mode in large reported unbounded error zero below boundary above; do
    "$tmpd/arg-max" "$mode" "$tmpd/script" >"$tmpd/stdout" 2>"$tmpd/stderr"
    cmp "$tmpd/script" "$tmpd/stdout"
    if [ "$mode" = above ]; then
        grep -F 'WARNING!!' "$tmpd/stderr" >/dev/null
        grep -F 'returns 124 bytes' "$tmpd/stderr" >/dev/null
        grep -F 'is 100 bytes length' "$tmpd/stderr" >/dev/null
    elif [ -s "$tmpd/stderr" ]; then
        echo "FAIL: unexpected warning for $mode limit" >&2
        cat "$tmpd/stderr" >&2
        exit 1
    fi
    checks=$((checks + 1))
    echo "PASS: $mode limit"
done

# The same input must still be read intact when no size query is available.
build_driver -DTEST_NO_ARG_MAX
"$tmpd/arg-max" above "$tmpd/script" >"$tmpd/stdout" 2>"$tmpd/stderr"
cmp "$tmpd/script" "$tmpd/stdout"
if [ -s "$tmpd/stderr" ]; then
    cat "$tmpd/stderr" >&2
    exit 1
fi
checks=$((checks + 1))
echo 'PASS: no _SC_ARG_MAX'
echo "ARG_MAX regressions: $checks passed"
