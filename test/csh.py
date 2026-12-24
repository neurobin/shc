"""Compare C shell scripts and compiled programs with and without a terminal."""
import os
import shutil
import subprocess
import sys
import tempfile


def run(program, args, terminal):
    command = [program] + args
    data = b"input line\n"
    options = dict(stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=10)
    if terminal:
        # Only stdin needs a terminal. Keep stdout and stderr separate so an
        # "Event not found" diagnostic cannot hide behind a successful exit.
        master, slave = os.openpty()
        try:
            os.write(master, data)
            result = subprocess.run(command, stdin=slave, **options)
        finally:
            os.close(master)
            os.close(slave)
    else:
        result = subprocess.run(command, input=data, **options)
    return result.returncode, result.stdout, result.stderr


def check(shell, suffix, body, args, flags, label):
    with open("script", "w") as script:
        script.write("#!" + shell + suffix + "\n" + body)
    os.chmod("script", 0o755)
    subprocess.check_call([shc] + flags + ["-f", "script", "-o", "compiled"])
    for terminal in (True, False):
        mode = "terminal" if terminal else "pipe"
        case = "{}{} {} ({})".format(shell, suffix, label, mode)
        expected = run("./script", args, terminal)
        actual = run("./compiled", args, terminal)
        if expected[2] or actual != expected:
            sys.exit("FAIL: {}\nnative: {!r}\ncompiled: {!r}".format(
                case, expected, actual))
        print("PASS: " + case)


shc = os.path.abspath(sys.argv[1])
shells = []
for name in ("csh", "tcsh"):
    path = shutil.which(name)
    if path:
        shells.append(os.path.abspath(path))
    else:
        print("SKIP: {} is unavailable".format(name))

with tempfile.TemporaryDirectory() as tmp:
    os.environ["HOME"] = tmp
    os.chdir(tmp)
    for shell in shells:
        check(shell, "", "echo Hello world\n# A comment\n", [], [], "comment")
        check(shell, " -f", """\
set tmp='"apple"'
echo $tmp
set tmp='"banana"'
echo $tmp
""", [], [], "shebang")
        check(shell, " -f", """\
echo "$#argv" "$argv[1]" "$argv[2]" "# literal" # trailing comment
test -t 0
echo tty=$status
set line = "$<"
echo "$line"
exit 27
""", ["two words", "-f"], ["-r"], "arguments, stdin and exit status")
        # Exceed typical pipe capacities to catch blocking writes before exec.
        check(shell, "", "# padding\n" * 10000 + "echo end\n", [], [], "large script")
