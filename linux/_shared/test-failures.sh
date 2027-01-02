#!/bin/bash
# No -e: a check that fails is a result here, not a reason to stop.
set -uo pipefail

# =============================================================================
# This script checks what all setup scripts rely on when something fails:
# - A step that fails stops the script, is named and leaves no completion
#   marker, and the next run continues once the cause is gone
# - run-setup.sh starts no script after one that failed, and none at all when
#   one is missing or there twice
# - The list of update-all.sh has the parts of the scripts it starts
# - fetch tries again, and fetch_text never prints half an answer
# - On a release that is not known, the setup refuses to run, and the rest goes
#   by the latest release of that system
#
# It works with stand-ins for the setup scripts, so it says nothing about their
# single steps. Everything happens in throwaway containers, one for each
# release and all at once, so it is safe on any machine with Docker. It takes
# about half a minute and needs the network, which is why no commit hook runs
# it: run it after changes to common.sh or run-setup.sh.
# =============================================================================

# -----------------------------------------------------------------------------
# On the machine: start the containers
# -----------------------------------------------------------------------------
# The scripts are copied, because Bash reads a script while it runs.
if [ "${1:-}" != "--in-container" ]; then
    cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
    CONTAINERS=()
    trap '[ ${#CONTAINERS[@]} -eq 0 ] || docker rm -f "${CONTAINERS[@]}" > /dev/null' EXIT
    trap 'exit 130' INT
    # The image of each release is the one Alacritty is built in.
    FOLDERS=()
    IMAGES=()
    for file in ../*/*/distro.sh; do
        FOLDERS+=("$(dirname "${file#../}")")
        IMAGES+=("$(sed -n 's/^BUILD_IMAGE="\(.*\)"$/\1/p' "$file")")
    done
    for index in "${!IMAGES[@]}"; do
        container="$(docker create "${IMAGES[index]}" bash /setup/_shared/test-failures.sh --in-container "${FOLDERS[index]}")" || exit 1
        CONTAINERS+=("$container")
        docker cp -q .. "$container:/setup" || exit 1
        docker start "$container" > /dev/null || exit 1
    done
    STATUS=0
    for index in "${!IMAGES[@]}"; do
        echo "${IMAGES[index]}:"
        [ "$(docker wait "${CONTAINERS[index]}")" = "0" ] || STATUS=1
        docker logs "${CONTAINERS[index]}" 2>&1
    done
    exit "$STATUS"
fi

# -----------------------------------------------------------------------------
# In the container: prepare
# -----------------------------------------------------------------------------
cd /setup/_shared || exit 1
if ! { apt-get update && apt-get install -y --no-install-recommends curl python3; } > /tmp/apt.log 2>&1; then
    tail /tmp/apt.log
    exit 1
fi

# Stand-ins for the desktop session and for sudo, which run-setup.sh asks for.
export DISPLAY=:0
for name in busctl sudo; do
    printf '#!/bin/sh\nexit 0\n' > "/usr/local/bin/$name"
    chmod +x "/usr/local/bin/$name"
done

MARKERS="$HOME/.local/state/dev-workstation"
ERRORS=0
wrong() {
    echo "WRONG: $1" >&2
    ERRORS=$((ERRORS + 1))
}

# run STATUS WHAT COMMAND... - runs a command, which has to end with STATUS.
# The checks after it are about its output.
run() {
    local wanted="$1" status=0
    WHAT="$2"
    shift 2
    OUTPUT="$("$@" 2>&1 < /dev/null)" || status=$?
    [ "$status" -eq "$wanted" ] || wrong "$WHAT: the exit code is $status, not $wanted."
}
says() {
    [[ "$OUTPUT" == *"$1"* ]] || wrong "$WHAT: \"$1\" is not in the output."
}
says_not() {
    [[ "$OUTPUT" != *"$1"* ]] || wrong "$WHAT: \"$1\" is in the output."
}
marker() {
    [ -e "$MARKERS/setup-$1.done" ] || wrong "$WHAT: setup-$1.sh has no marker."
}
no_marker() {
    [ ! -e "$MARKERS/setup-$1.done" ] || wrong "$WHAT: setup-$1.sh has a marker."
}

# stand_in NAME CODE - writes setup-NAME.sh, with CODE as its only step.
stand_in() {
    cat > "setup-$1.sh" << EOF
#!/bin/bash
set -euo pipefail
source "\$(dirname "\${BASH_SOURCE[0]}")/common.sh"
setup_begin "\$@"
stop_at_failure
setup_invalidate
echo "STARTED $1"
part() {
    $2
}
attempt "the step of $1" part
echo "WENT ON $1"
setup_end
EOF
    chmod +x "setup-$1.sh"
}

# -----------------------------------------------------------------------------
# A step that fails
# -----------------------------------------------------------------------------
# fails WHAT CODE MESSAGE - the step stops at once, and the script with it.
fails() {
    stand_in 00-test "$2"
    run 1 "$1" ./setup-00-test.sh
    says "This failed: $3"
    says "/setup/_shared/setup-00-test.sh"
    says_not "WENT ON"
    no_marker 00-test
}
rm setup-0*.sh
fails "a command that fails" 'false; echo "WENT ON"' "the step of 00-test"
fails "a pipe that fails" 'false | cat; echo "WENT ON"' "the step of 00-test"
fails "a program that is missing" 'need no-such-program; echo "WENT ON"' "the step of 00-test (no-such-program is missing)"
fails "a failure the step reports" 'failed "this one thing"; echo "WENT ON"' "this one thing"

stand_in 00-test true
run 0 "the cause is gone" ./setup-00-test.sh
says "WENT ON"
marker 00-test
run 0 "completed before" ./setup-00-test.sh
says "already completed"
says_not "STARTED"

stand_in 00-test false
run 1 "a failure with --force" ./setup-00-test.sh --force
says "/setup/_shared/setup-00-test.sh --force"
no_marker 00-test

# -----------------------------------------------------------------------------
# run-setup.sh
# -----------------------------------------------------------------------------
for name in 02-a 03-b 04-c 05-d 06-e; do
    stand_in "$name" true
done
stand_in 04-copy true
run 1 "run-setup.sh with two scripts of one number" ./run-setup.sh
says "/setup/_shared/setup-04-c.sh"
says "/setup/_shared/setup-04-copy.sh"
says_not "STARTED"
rm setup-04-copy.sh
mv setup-05-d.sh other.sh
run 1 "run-setup.sh without one of the scripts" ./run-setup.sh
says "setup-05-*.sh"
says_not "STARTED"
mv other.sh setup-05-d.sh

run 1 "run-setup.sh without a desktop" env -u DISPLAY ./run-setup.sh
says_not "STARTED"

stand_in 04-c false
run 1 "run-setup.sh with a failure" ./run-setup.sh
says "This failed: the step of 04-c"
says "setup-04-c.sh did not complete"
says "/setup/_shared/run-setup.sh"
says_not "STARTED 05-d"
marker 03-b
no_marker 04-c

stand_in 04-c true
run 0 "run-setup.sh once the cause is gone" ./run-setup.sh
says_not "STARTED 03-b"
says "STARTED 04-c"
says "STARTED 06-e"

# -----------------------------------------------------------------------------
# A script that update-all.sh starts
# -----------------------------------------------------------------------------
# The list at the end has the parts of the other script. Here with a stand-in
# for each of the two.
cat > outer.sh << 'EOF'
#!/bin/bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
collect_failures
attempt "the inner script" run_script ./inner.sh
echo "LIST"
show_results
EOF
# inner STATUS WHAT CODE - runs both, with CODE as the inner script.
inner() {
    # shellcheck disable=SC2016 # for the script that is written
    printf '#!/bin/bash\nset -euo pipefail\nsource "$(dirname "$0")/common.sh"\n%s\n' "$3" > inner.sh
    chmod +x inner.sh outer.sh
    run "$1" "$2" ./outer.sh
    OUTPUT="${OUTPUT##*LIST}"
}
inner 0 "a started script that succeeds" 'collect_failures; attempt "part one" true; left_out "part two"; show_results'
says "✓ part one"
says "– part two"
says_not "the inner script"
inner 1 "a started script with a failure" 'collect_failures; attempt "part one" true; attempt "part two" false; show_results'
says "✓ part one"
says "✗ part two"
says_not "the inner script"
inner 1 "a started script that stops" 'stop_at_failure; attempt "part one" true; attempt "part two" false'
says "✓ part one"
says "✗ part two - "
says_not "the inner script"
inner 1 "a started script that ends before its first part" 'exit 1'
says "✗ the inner script"
inner 1 "a started script that ends in between" 'collect_failures; attempt "part one" false; exit 1'
says "✗ part one"
says "✗ the inner script"
inner 0 "a started script with nothing to do" 'exit 0'
says "✓ the inner script"

# -----------------------------------------------------------------------------
# Downloads
# -----------------------------------------------------------------------------
# A small web server: /missing and /broken answer with an error, /cut and
# /reset end in the middle, /stall stops in the middle, and /once does so only
# the first time.
cat > /tmp/server.py << 'EOF'
import socket, struct, threading, time

seen = set()

def answer(client):
    path = client.recv(4096).decode().split()[1]
    errors = {"/missing": 404, "/broken": 503}
    if path in errors:
        client.sendall(b"HTTP/1.1 %d x\r\nContent-Length: 0\r\n\r\n" % errors[path])
    else:
        whole = path == "/once" and path in seen
        seen.add(path)
        client.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: 20\r\n\r\n" + b"0123456789" * (1 + whole))
        if path == "/stall" or path == "/once" and not whole:
            time.sleep(30)
        elif path == "/reset":
            time.sleep(0.2)
            client.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
    client.close()

server = socket.create_server(("127.0.0.1", 8000))
print("ready", flush=True)
while True:
    threading.Thread(target=answer, args=(server.accept()[0],), daemon=True).start()
EOF
exec {SERVER}< <(exec python3 /tmp/server.py)
read -r -t 10 -u "$SERVER" || wrong "The web server does not start."

# A connection that has stopped is given up after a minute, here after two
# seconds.
sed -i 's/--speed-time 60/--speed-time 2/' common.sh
grep -q -e '--speed-time 2 ' common.sh || wrong "fetch has another stall limit, which this test shortens."

# The downloads wait before each attempt, so all of them run at once. Each
# writes its exit code and its output to a file.
PIDS=()
download_test() {
    {
        bash -c 'source ./common.sh; "$@"' - "${@:2}" > "/tmp/$1.out" 2> /dev/null
        echo "$?" > "/tmp/$1.status"
    } &
    PIDS+=($!)
}
URL=http://127.0.0.1:8000
for name in broken cut reset stall; do
    download_test "$name" fetch -o /dev/null -w '%{num_retries}' "$URL/$name"
done
# Nothing listens on port 1.
download_test refused fetch -o /dev/null -w '%{num_retries}' http://127.0.0.1:1
download_test missing fetch_optional -o /dev/null -w '%{num_retries}' "$URL/missing"
download_test half fetch_text "$URL/stall"
download_test once fetch_text "$URL/once"
# Not for the web server, which does not end.
wait "${PIDS[@]}"

# downloaded NAME SUCCESS OUTPUT
downloaded() {
    local status output
    status="$(cat "/tmp/$1.status")"
    output="$(cat "/tmp/$1.out")"
    if [ "$2" = "yes" ]; then
        [ "$status" -eq 0 ] || wrong "The download \"$1\" ends with $status."
    else
        [ "$status" -ne 0 ] || wrong "The download \"$1\" counts as a success."
    fi
    [ "$output" = "$3" ] || wrong "The download \"$1\" gives \"$output\", not \"$3\"."
}
for name in broken cut reset stall refused; do
    downloaded "$name" no 3
done
downloaded missing no 0
downloaded half no ""
downloaded once yes 01234567890123456789

# -----------------------------------------------------------------------------
# Another release
# -----------------------------------------------------------------------------
# os_release ID VERSION [LIKE] - makes the container another system.
os_release() {
    printf 'ID=%s\nVERSION_ID="%s"\nVERSION_CODENAME=other\nID_LIKE="%s"\n' "$1" "$2" "${3:-}" > /etc/os-release.new
    ln -sf os-release.new /etc/os-release
}
# folder WHAT SUPPORTED FOLDER - whether the scripts know the release, and the
# folder they go by.
folder() {
    # shellcheck disable=SC2016 # for the bash that is started
    run 0 "$1" bash -c 'source ./common.sh; echo "$RELEASE_SUPPORTED $DISTRO_DIR"'
    [ "$OUTPUT" = "$2 /setup/$3" ] || wrong "$1: the scripts go by \"$OUTPUT\", not by \"$2 /setup/$3\"."
}
# latest SYSTEM - the folder of its latest release, which an unknown one has to
# go by. The names begin with the version.
latest() {
    (cd /setup && printf '%s\n' "$1"/*/) | sort -V | sed -n '$s|/$||p'
}
folder "this release" 1 "$2"
stand_in 00-test true
os_release debian 14
folder "a newer Debian" 0 "$(latest debian)"
run 1 "the setup on a newer Debian" ./setup-00-test.sh --force
says "Ubuntu 26.04 and Debian 13"
says_not "STARTED"
os_release debian ""
folder "Debian testing, which has no number" 0 "$(latest debian)"
os_release ubuntu 28.04 debian
folder "a newer Ubuntu" 0 "$(latest ubuntu)"
os_release linuxmint 23 "ubuntu debian"
folder "a system made from Ubuntu" 0 "$(latest ubuntu)"
os_release fedora 45
run 1 "another system" ./setup-00-test.sh --force
says "only know Ubuntu and Debian"
says_not "STARTED"

if [ "$ERRORS" -gt 0 ]; then
    exit 1
fi
echo "The scripts stop, continue and download as they should."
