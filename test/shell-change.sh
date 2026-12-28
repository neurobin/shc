#!/bin/bash
# Change only a private interpreter, without touching the system shell.
set -eu
export LC_ALL=C
shc=$1
case $shc in
    /*) ;;
    *) shc="$PWD/$shc" ;;
esac
tmpd=$(mktemp -d)
trap 'rm -rf "$tmpd"' EXIT
cd "$tmpd"
checks=0

# A small forwarding script also works where copies of system binaries
# cannot be run. The compiled program always uses the same interpreter path.
cat >./sh <<'SH'
#!/bin/sh
exec /bin/sh "$@"
SH
chmod +x sh
cat >script <<'SH'
#!./sh
echo ran >marker
echo "$1"
SH

verify() {
    local prog=$1 result=$2 status=0 wanted=1
    : >marker
    : >expected_out
    : >expected_err
    : >expected_marker
    case $result in
        ok)
            wanted=0
            echo hello >expected_out
            echo ran >expected_marker
            ;;
        changed)
            printf './%s: script verification failed. Shell file metadata may have changed. Recompile on this system or use shc -r for portability.\n' "$prog" >expected_err
            ;;
        expired)
            printf './%s: has expired!\nexpiration message\n' "$prog" >expected_err
            ;;
        missing)
            printf './%s: No such file or directory: ./sh\n' "$prog" >expected_err
            ;;
    esac
    "./$prog" hello >out 2>err || status=$?
    if [ "$status" -ne "$wanted" ] || ! cmp -s expected_marker marker ||
       ! cmp -s expected_out out || ! cmp -s expected_err err; then
        echo "FAIL: $prog ($result, exit $status, expected $wanted)" >&2
        diff -u expected_out out >&2 || true
        diff -u expected_err err >&2 || true
        exit 1
    fi
    checks=$((checks + 1))
    echo "PASS: $1 $2"
}

"$shc" -f script -o bound
"$shc" -S -f script -o setuid_mode
"$shc" -e "01/01/$(($(date +%Y) + 1))" -f script -o future
"$shc" -r -f script -o portable
"$shc" -r -S -f script -o portable_s
"$shc" -e 01/01/2000 -m 'expiration message' -f script -o past
"$shc" -r -S -e 01/01/2000 -m 'expiration message' -f script -o past_rs

for prog in bound setuid_mode future portable portable_s; do
    verify "$prog" ok
done
verify past expired
verify past_rs expired

# Same path and identical bytes, but a different inode.
cp -p sh replacement
mv replacement sh
for prog in bound setuid_mode future; do
    verify "$prog" changed
done
verify portable ok
verify portable_s ok
verify past expired
verify past_rs expired

# A fresh build works again. A metadata-only change must also be detected.
"$shc" -f script -o rebuilt
verify rebuilt ok
touch -t 200001010000 sh
verify rebuilt changed
verify portable ok

# Missing files must retain the system error and the interpreter path.
mv sh moved
verify rebuilt missing
echo "Shell change regressions: $checks passed"
