#!/bin/bash
# Run compiled Tcl scripts with a real Expect interpreter.
set -eu
shc=${1:-shc}
case $shc in
    /*) ;;
    */*) shc="$PWD/$shc" ;;
    *) shc=$(command -v "$shc") ;;
esac
expect_path=$(type -P expect || true)
if [ -z "$expect_path" ]; then
    echo 'SKIP: Expect is not installed'
    exit 0
fi
case $expect_path in /*) ;; *) expect_path="$PWD/$expect_path" ;; esac

tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT
cd "$tmpd"
checks=0

check() {
    local label=$1 wanted=$2 status=0
    shift 2
    "$program" "$@" <input >out 2>err || status=$?
    if [ "$status" -ne "$wanted" ] || ! cmp -s expected out || [ -s err ]; then
        echo "FAIL: $label (exit $status, expected $wanted)" >&2
        cat err >&2
        diff -u expected out >&2 || true
        exit 1
    fi
    checks=$((checks + 1))
    echo "PASS: $label"
}

printf 'input line\n' >input
program="./expect [test] \$literal"
args=('-c' 'puts unexpected' 'two words' '' "[] \$x; {a}" '*' '--' $'one\ntwo')
paths=("$expect_path")
if [ -x /bin/expect ] && [ /bin/expect != "$expect_path" ]; then
    paths+=(/bin/expect)
fi
for interpreter in "${paths[@]}"; do
    for suffix in '' ' -f'; do
        printf '#!%s%s\n' "$interpreter" "$suffix" >script
        cat >>script <<'SCRIPT'
if {[info script] ne $argv0 || [info level] != 0} {exit 41}
puts "name=$argv0"
puts "argc=$argc"
foreach arg $argv {puts "<$arg>"}
puts [gets stdin]
SCRIPT
        for opt in '' '-r'; do
            label="$interpreter$suffix ${opt:-default}"
            "$shc" ${opt:+"$opt"} -f script -o compiled
            mv compiled "$program"
            printf 'name=%s\nargc=0\ninput line\n' "$program" >expected
            check "$label no arguments" 0
            {
                printf 'name=%s\nargc=%s\n' "$program" "${#args[@]}"
                printf '<%s>\n' "${args[@]}"
                cat input
            } >expected
            check "$label literal arguments" 0 "${args[@]}"
        done
    done
done

program=./compiled
printf "#!%s --\nputs [lindex \$argv 0]\nreturn\n" "$expect_path" >script
"$shc" -i -c -f script -o compiled
printf '%s\n' '-f' >expected
check 'explicit inline option and -- shebang' 0 -f

printf '#!%s -f\n' "$expect_path" >script
cat >>script <<'SCRIPT'
set timeout 5
log_user 0
spawn -noecho /bin/sh -c {printf "ready? "; read answer; printf "got:%s\n" "$answer"}
expect {
    -exact "ready? " {}
    timeout {exit 42}
    eof {exit 43}
}
send -- "two words\r"
expect {
    -exact "got:two words" {puts "matched"}
    timeout {exit 44}
    eof {exit 45}
}
expect eof
if {[lrange [wait] 2 3] ne {0 0}} {exit 46}
exit 27
SCRIPT
"$shc" -f script -o compiled
printf 'matched\n' >expected
check 'spawn, expect, send, wait and exit status' 27

printf '#!%s\nerror "expected failure"\n' "$expect_path" >script
"$shc" -f script -o compiled
status=0
./compiled <input >out 2>err || status=$?
if [ "$status" -ne 1 ] || [ -s out ] || ! grep -F 'expected failure' err >/dev/null; then
    echo 'FAIL: uncaught Tcl error' >&2
    cat out err >&2
    exit 1
fi
checks=$((checks + 1))
echo 'PASS: uncaught Tcl error'
echo "Expect regressions: $checks passed"
