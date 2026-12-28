#!/bin/bash
# Check the warning threshold and execute programs around the per-string limit.
set -eu
shc=$1
case $shc in
    /*) ;;
    *) shc="$PWD/$shc" ;;
esac
tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT
cd "$tmpd"

os=$(uname -s)
case $os in
    Linux|Darwin) ;;
    *) echo 'SKIP: large-script checks require Linux or macOS'; exit 0 ;;
esac
limit=$((32 * $(getconf PAGESIZE)))
max_script=$((limit - 4096 - 1))
total=$(getconf ARG_MAX 2>/dev/null || true)
case $total in ''|*[!0-9]*) total=0 ;; esac
args=('two words' '' '-c' "\$(echo unexpected)" '*')
printf 'input line\n' >input

check() {
    local shell=$1 bytes=$2 flag=${3-} status=0
    # Leave room for the environment, the padding and the shell invocation.
    if [ "$total" -gt 0 ] && [ "$((bytes + 65536))" -gt "$total" ]; then
        echo "SKIP: $bytes bytes too close to total ARG_MAX ($total)"
        return
    fi
    printf '#!%s\n#' "$shell" >script
    # No final newline. At the first oversized byte, a split falls inside 27.
    cat >body <<'SCRIPT'
IFS= read -r line
printf '%s\n' "$0" "$#" "$@" "$line"
SCRIPT
    printf 'exit 27' >>body
    local fill=$((bytes - $(wc -c <script) - $(wc -c <body) - 1))
    {
        head -c "$fill" /dev/zero | tr '\000' x
        printf '\n'
        cat body
    } >>script
    [ "$(wc -c <script)" -eq "$bytes" ]
    "$shc" ${flag:+"$flag"} -f script -o compiled 2>log || { cat log >&2; exit 1; }

    if [ "$os" = Linux ] && [ "$bytes" -gt "$max_script" ]; then
        if ! grep -F "single-argument limit of $limit bytes" log >/dev/null; then
            echo "FAIL: missing per-argument warning for $bytes bytes" >&2
            cat log >&2
            exit 1
        fi
    elif grep -F 'single-argument limit' log >/dev/null; then
        echo "FAIL: unexpected per-argument warning for $bytes bytes" >&2
        cat log >&2
        exit 1
    fi

    printf '%s\n' ./compiled "${#args[@]}" "${args[@]}" 'input line' >expected
    ./compiled "${args[@]}" <input >out 2>err || status=$?
    if [ "$status" -ne 27 ] || [ -s err ] || ! cmp -s expected out; then
        echo "FAIL: $shell $bytes bytes (exit $status, expected 27)" >&2
        cat err >&2
        diff -u expected out >&2 || true
        exit 1
    fi
    echo "PASS: $shell $bytes bytes ${flag:-default}"
}

check /bin/bash "$max_script"
check /bin/bash "$((max_script + 1))"
check /bin/bash 133040 -r
check /bin/bash 230790
# This needs three arguments on Linux with 4 KiB pages.
check /bin/sh 300000
for name in dash ksh zsh; do
    if shell=$(type -P "$name"); then
        check "$shell" 133040
    fi
done
