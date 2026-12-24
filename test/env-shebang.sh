#!/bin/bash
# Check the interpreter selected at compile time and both runtime invocations.
set -eu

shc=${1:-shc}
case "$shc" in
    /*) ;;
    */*) shc="$PWD/$shc" ;;
    *) shc=$(command -v "$shc") ;;
esac
tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT
cd "$tmpd"
checks=0

pass() {
    checks=$((checks + 1))
    echo "PASS: $*"
}

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

# Skip directories and non-executables, then select the first executable.
mkdir -p dir/bash blocked 'local bin' elsewhere
touch blocked/bash
ln -s "$(type -P bash)" 'local bin/bash'
cat >script <<'SCRIPT'
#!/usr/bin/env bash
args=("$@")
printf 'argc=%s\n' "${#args[@]}"
printf '<%s>\n' "${args[@]}"
SCRIPT
args=('two words' '' '*' "single'quote" '-n')
expected=$(/bin/bash script "${args[@]}")
for opt in '' '-r'; do
    PATH="dir:blocked:local bin:$PATH" "$shc" ${opt:+"$opt"} -f script -o compiled
    output=$(cd elsewhere && PATH=/nonexistent ../compiled "${args[@]}")
    [ "$output" = "$expected" ] || fail "changed arguments (${opt:-default})"
    mv 'local bin/bash' saved-bash
    if ./compiled >out 2>err; then
        fail 'compiled script switched to a different Bash'
    fi
    grep -F 'local bin/bash' err >/dev/null || fail 'wrong interpreter path'
    mv saved-bash 'local bin/bash'
    pass "env bash, argument boundaries and fixed path (${opt:-default})"
done

cat >script <<'SCRIPT'
#!/usr/bin/env sh
printf '%s' "$1"
SCRIPT
ln -s /bin/sh sh
PATH=":$PATH" "$shc" -f script -o compiled
[ "$(cd elsewhere && ../compiled 'two words')" = 'two words' ] || fail 'env sh'
rm sh
if ./compiled >out 2>err; then
    fail 'empty PATH entry did not select the current directory'
fi
pass 'env sh and empty PATH entry'

ln -s /bin/sh 'local bin/custom-shell'
cat >script <<'SCRIPT'
#!/bin/env custom-shell
printf '%s' "$1"
SCRIPT
PATH="$tmpd/local bin:$PATH" "$shc" -i -c -x 'exec "%s" "$@"' -l '' -f script -o compiled
[ "$(./compiled custom)" = custom ] || fail 'explicit interpreter options'
pass 'absolute PATH entry and explicit interpreter options'

printf '#!/bin/sh -e\necho started\nfalse\necho unexpected\n' >script
"$shc" -f script -o compiled
if ./compiled >out 2>err || [ "$(cat out)" != started ]; then
    fail 'lost direct shebang option'
fi
pass 'direct shebang with an option'

reject() {
    local line=$1 message=$2
    printf '#!%s\necho unexpected\n' "$line" >invalid
    shift 2
    if "$@" "$shc" -f invalid -o invalid-bin >out 2>err; then
        fail "accepted $line"
    fi
    grep -F "$message" err >/dev/null || { cat err >&2; fail "$line"; }
    if [ -e invalid-bin ] || [ -e invalid.x.c ]; then
        fail "generated output for $line"
    fi
    pass "rejected $line"
}

reject '/usr/bin/env' 'expected a single interpreter name'
reject '/usr/bin/env -i' 'expected a single interpreter name'
reject '/usr/bin/env A=B' 'expected a single interpreter name'
reject '/usr/bin/env ./bash' 'expected a single interpreter name'
reject '/usr/bin/env -S bash -e' 'expected a single interpreter name'
reject '/usr/bin/env bash -e' 'expected a single interpreter name'
reject '/usr/bin/env shc-nonexistent-interpreter' 'not found in PATH'
reject '/usr/bin/env bash' 'PATH is unset' env -u PATH
reject '/usr/bin/env bash' 'not found in PATH' env PATH=dir:blocked
PATH="$tmpd/local bin:$PATH" reject '/usr/bin/env custom-shell' 'Unknown shell (custom-shell)'
echo "env shebang regressions: $checks passed"
