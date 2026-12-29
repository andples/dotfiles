#!/usr/bin/env bash
# Run install.sh and the shell config through every test machine, in Docker.
#
#   tests/install/run-all.sh                 every machine
#   tests/install/run-all.sh arch locked     just these
#   VERBOSE=1 tests/install/run-all.sh       also print every passing check
#   JOBS=1 tests/install/run-all.sh          one machine at a time (default: 4 at once)
#
# Machines: arch (stands in for Omarchy, run plain and as omarchy), ubuntu, debian, fedora,
# rocky8 (an older RHEL uni machine: tmux 2.7, no admin), alpine (busybox), locked (no
# admin and no git/zsh/python/tmux/ssh), bash32 (macOS's
# bash for the scripts). The macOS paths themselves run on every Linux machine with a uname
# that says Darwin; a real Mac run needs a Mac or a macOS CI runner.
#
# The repo is mounted read-only and copied into scratch homes inside the containers;
# install.sh never runs against this machine's HOME. Containers have no network.
# Exits non-zero if any check fails. shellcheck findings are reported, not failed on.
set -u
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
all="arch omarchy ubuntu debian fedora rocky8 alpine locked bash32"
machines=${*:-$all}
jobs=${JOBS:-4}
out=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-tests.XXXXXX")
trap 'rm -rf "$out"' EXIT
start=$(date +%s)

image_of() { case $1 in omarchy) echo arch ;; *) echo "$1" ;; esac; }

echo "building images"
built=
for m in $machines; do
  i=$(image_of "$m")
  case " $built " in *" $i "*) continue ;; esac
  [ -f "$here/Dockerfile.$i" ] || { echo "no machine called $m (have: $all)" >&2; exit 2; }
  docker build -q -f "$here/Dockerfile.$i" -t "dotfiles-test:$i" "$here" >/dev/null ||
    { echo "building $i failed" >&2; exit 1; }
  built="$built $i"
done

run_one() {
  local m=$1 extra=
  # Omarchy is found by /usr/share/omarchy (or $OMARCHY_PATH, which check.sh covers too)
  [ "$m" = omarchy ] && extra="--tmpfs /usr/share/omarchy"
  # shellcheck disable=SC2086
  docker run --rm --network none -e VERBOSE="${VERBOSE:-}" $extra \
    -v "$repo:/src:ro" -v "$here/check.sh:/check.sh:ro" \
    "dotfiles-test:$(image_of "$m")" bash /check.sh "$m" > "$out/$m.log" 2>&1
  echo $? > "$out/$m.rc"
}

echo "running: $machines"
running=0
for m in $machines; do
  run_one "$m" &
  running=$((running + 1))
  if [ "$running" -ge "$jobs" ]; then wait -n 2>/dev/null || wait; running=$((running - 1)); fi
done
wait

failed=
for m in $machines; do
  echo
  cat "$out/$m.log"
  [ "$(cat "$out/$m.rc" 2>/dev/null)" = 0 ] || failed="$failed $m"
done

# Report shellcheck findings, and which aren't in the known list (shellcheck-known.txt)
echo
echo "== shellcheck"
if command -v shellcheck >/dev/null 2>&1; then
  sc() {
    # shellcheck disable=SC2046
    (cd "$repo" && shellcheck -f gcc install.sh notes/.local/bin/* tests/*/*.sh \
      $(grep -lE '^#!.*(ba)?sh' bin/.local/bin/*) 2>/dev/null) |
      sed -E 's/:[0-9]+:[0-9]+:/:/' | LC_ALL=C sort
  }
  sc > "$out/sc"
  echo "$(wc -l < "$out/sc" | tr -d ' ') findings"
  known=$here/shellcheck-known.txt
  if [ -f "$known" ]; then
    new=$(LC_ALL=C comm -23 "$out/sc" "$known")
    if [ -n "$new" ]; then echo "not in shellcheck-known.txt:"; echo "$new" | sed 's/^/  /'
    else echo "no new findings"; fi
  fi
else
  echo "not installed, skipped"
fi

echo
echo "took $(( $(date +%s) - start ))s"
if [ -n "$failed" ]; then echo "FAILED:$failed"; exit 1; fi
echo "all passed"
