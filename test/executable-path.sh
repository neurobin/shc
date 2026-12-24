#!/bin/bash
# Exercise the name passed to a compiled script from a different directory.
set -eu
shc=${1:-shc}
case $shc in
    /*) ;;
    */*) shc="$PWD/$shc" ;;
    *) shc=$(command -v "$shc") ;;
esac

tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT
cd "$tmpd"
mkdir work 'install dir' "link's dir" blocked directory directory/launcher
touch blocked/launcher
printf 'installed\n' >'install dir/resource'
printf 'linked\n' >"link's dir/resource"
printf 'caller\n' >work/resource
ln -s '../install dir/launcher' "link's dir/launcher"
ln -s launcher 'install dir/with space'
ln -s '../install dir/launcher' work/local-tool

checks=0
check() {
    local label=$1 search=$2 command=$3 expected_name=$4 resource=$5
    shift 5
    {
        printf 'name=%s\n' "$expected_name"
        printf '%s\n' "$resource"
        printf 'argc=%s\n' "$#"
        if [ "$#" -gt 0 ]; then printf '<%s>\n' "$@"; fi
    } >expected
    if ! (cd work && PATH="$search:$PATH" "$command" "$@") >actual 2>err ||
       [ -s err ] || ! cmp -s expected actual; then
        echo "FAIL: $shell $label" >&2
        cat err >&2
        diff -u expected actual >&2 || true
        exit 1
    fi
    checks=$((checks + 1))
    echo "PASS: $shell $label"
}

args=('two words' '' '*' "single'quote" '-n')
for shell in /bin/sh /bin/bash; do
    printf '#!%s\n' "$shell" >script
    cat >>script <<'SCRIPT'
printf 'name=%s\n' "$0"
cat "$(dirname "$0")/resource" || exit 1
printf 'argc=%s\n' "$#"
if [ "$#" -gt 0 ]; then printf '<%s>\n' "$@"; fi
SCRIPT
    for option in '' '-r'; do
        # Install after compiling so the executable can be moved or renamed.
        "$shc" ${option:+"$option"} -f script -o built
        mv built 'install dir/launcher'
        bin="$tmpd/install dir"
        check "PATH ${option:-default}" "../directory:../blocked:$bin" launcher \
            "$bin/launcher" installed "${args[@]}"
        check "relative PATH ${option:-default}" '../install dir' launcher \
            '../install dir/launcher' installed
        check "first match and symlink ${option:-default}" "$tmpd/link's dir/:$bin" launcher \
            "$tmpd/link's dir/launcher" linked "${args[@]}"
        check "spaces ${option:-default}" "$bin" 'with space' \
            "$bin/with space" installed "${args[@]}"
        check "empty PATH component ${option:-default}" '' local-tool \
            ./local-tool caller "${args[@]}"
        check "explicit relative ${option:-default}" "$bin" '../install dir/launcher' \
            '../install dir/launcher' installed "${args[@]}"
        check "explicit absolute ${option:-default}" "$bin" "$bin/launcher" \
            "$bin/launcher" installed "${args[@]}"
    done
done
echo "Executable path regressions: $checks passed"
