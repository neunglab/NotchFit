#!/bin/zsh
# Run in the Mac's interactive Terminal, with no other NotchFit instance open.
# Supply an absolute path to the installed or mounted release .app.
set -euo pipefail
zmodload zsh/datetime
APP="${1:?Usage: measure-mock.zsh /path/to/NotchFit.app}"
BIN="$APP/Contents/MacOS/NotchFit"
[[ -x "$BIN" ]] || { print -u2 "App executable not found"; exit 1; }
TMP=$(mktemp -d)
pid=''
trap 'if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT
print "App allocated size (KiB): $(du -sk "$APP" | awk '{print $1}')"
print "Architectures: $(lipo -archs "$BIN")"
start=$EPOCHREALTIME
"$BIN" --mock --probe=idle > "$TMP/idle.log" 2>&1 &
pid=$!
while ! grep -q 'PROBE ready' "$TMP/idle.log"; do
  if ! kill -0 "$pid" 2>/dev/null || (( EPOCHREALTIME - start > 15 )); then
    cat "$TMP/idle.log"; print -u2 "Startup probe failed"; exit 1
  fi
  sleep 0.02
done
printf 'Startup to loaded mock window: %.3f s\n' "$(( EPOCHREALTIME - start ))"
sleep 2
print "Idle samples (PID RSS_KiB CPU_percent):"
for sample in 1 2 3; do
  ps -p "$pid" -o pid=,rss=,%cpu=
  sleep 1
done
wait "$pid"
if kill -0 "$pid" 2>/dev/null; then print "Idle probe process still exists"; exit 1; fi
pid=''
print "Idle probe exited; its PID no longer exists."
for probe in close apply-quit failure; do
  "$BIN" --mock "--probe=$probe" > "$TMP/$probe.log" 2>&1 &
  pid=$!
  started=$EPOCHREALTIME
  while kill -0 "$pid" 2>/dev/null; do
    if (( EPOCHREALTIME - started > 15 )); then print -u2 "Timed out: $probe"; exit 1; fi
    sleep 0.1
  done
  wait "$pid"
  pid=''
  cat "$TMP/$probe.log"
  case "$probe" in
    close) grep -q 'PROBE final-window-close' "$TMP/$probe.log";;
    apply-quit) grep -q 'PROBE verified=true' "$TMP/$probe.log"; grep -q 'close-blocked=true quit-blocked=true' "$TMP/$probe.log";;
    failure) grep -q 'failed=true open=true rollback=true' "$TMP/$probe.log";;
  esac
done
print "Mock lifecycle checks passed."
