#!/bin/bash
# Live drive of the per-task temp base inside a Termux-like container:
# a system temp root that is not usable, a host temp directory in TMPDIR.
set -u
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH
WORK=/work
SRC=$WORK/src
BASE_SRC=$WORK/base
LOG=$WORK/out
mkdir -p "$LOG"

say() { printf '\n=== %s ===\n' "$*"; }

prep_home() { # <tree> <home> <id> <git-init?>
  tree=$1; home=$2; id=$3; gitinit=$4
  rm -rf "$home"
  mkdir -p "$home"
  (cd "$tree" && tar -cf - .) | (cd "$home" && tar -xf -)
  rm -f "$home/.git"
  mkdir -p "$home/state" "$home/data" "$home/config" "$home/projects"
  printf '%s\n' "$id" > "$home/.fm-secondmate-home"
  printf '# Charter\n\nIdle lab second mate used by a live temp-base check.\n' > "$home/data/charter.md"
  printf 'claude\n' > "$home/config/secondmate-harness"
  printf 'claude\n' > "$home/config/crew-harness"
  printf 'tmux\n' > "$home/config/backend"
  if [ "$gitinit" = yes ]; then
    git -C "$home" init -q -b main
    git -C "$home" add -A >/dev/null 2>&1
    git -C "$home" -c user.name=lab -c user.email=lab@example.invalid commit -q -m "lab mate home" >/dev/null 2>&1
  fi
}

spawn_variant() { # <label> <tree> <id> <env-mode>
  label=$1; tree=$2; id=$3; mode=$4
  say "variant: $label (tree=$(basename "$tree"), id=$id, mode=$mode)"
  lab=$WORK/lab-$label
  mate=$WORK/mate-$label
  prep_home "$tree" "$lab" "$id" no
  prep_home "$tree" "$mate" "$id" yes
  printf -- '- %s - lab mate (home: %s; scope: second-mate live validation; projects: ; added 2026-01-01)\n' \
    "$id" "$mate" > "$lab/data/secondmates.md"
  mkdir -p "$WORK/tmp" "$WORK/home" "$WORK/tmux"
  chmod 700 "$WORK/tmp" "$WORK/home"
  rm -rf "$WORK/tmp/fm-$id" "$WORK/tmp/fm-$id+"* "$WORK/home/.cache"
  case "$mode" in
    termux)
      out=$(cd "$lab" && timeout 120 env TMPDIR="$WORK/tmp" HOME="$WORK/home" FM_HOME="$lab" \
        FM_CONFIG_OVERRIDE="$mate/config" FM_SKIP_SECONDMATE_INHERIT=1 FM_SKIP_SECONDMATE_SYNC=1 \
        TMUX_TMPDIR="$WORK/tmux" bash "$tree/bin/fm-spawn.sh" "$id" --secondmate 2>&1)
      rc=$?
      ;;
    scrubbed)
      out=$(cd "$lab" && timeout 120 env -i HOME="$WORK/home" PATH="$PATH" FM_HOME="$lab" \
        FM_CONFIG_OVERRIDE="$mate/config" FM_SKIP_SECONDMATE_INHERIT=1 FM_SKIP_SECONDMATE_SYNC=1 \
        TMUX_TMPDIR="$WORK/tmux" bash "$tree/bin/fm-spawn.sh" "$id" --secondmate 2>&1)
      rc=$?
      ;;
    shared)
      mkdir -p "$WORK/shared"
      chmod 0777 "$WORK/shared"
      out=$(cd "$lab" && timeout 120 env TMPDIR="$WORK/shared" HOME="$WORK/home" FM_HOME="$lab" \
        FM_CONFIG_OVERRIDE="$mate/config" FM_SKIP_SECONDMATE_INHERIT=1 FM_SKIP_SECONDMATE_SYNC=1 \
        TMUX_TMPDIR="$WORK/tmux" bash "$tree/bin/fm-spawn.sh" "$id" --secondmate 2>&1)
      rc=$?
      ;;
  esac
  printf '%s\n' "$out" > "$LOG/$label.out"
  printf 'exit=%s\n' "$rc"
  printf -- '--- spawn output (tail) ---\n'
  printf '%s\n' "$out" | tail -14
  printf -- '--- per-task paths found ---\n'
  find "$WORK/tmp" "$WORK/shared" "$WORK/home/.cache" -maxdepth 4 -name "fm-$id*" -print 2>/dev/null | sort
  printf -- '--- permissions of the per-task root and its parent ---\n'
  find "$WORK/tmp" "$WORK/shared" "$WORK/home/.cache" -maxdepth 4 -name "fm-$id" -exec stat -c '%A %U %n' {} \; 2>/dev/null
  printf -- '--- task record ---\n'
  grep -E '^(tasktmp|home|backend|harness)=' "$lab/state/$id.meta" 2>/dev/null || echo '(no task record)'
  printf -- '--- staged launch files ---\n'
  find "$WORK/tmp" "$WORK/shared" "$WORK/home/.cache" -maxdepth 5 -name 'launch.*.sh' -path "*fm-$id*" -print 2>/dev/null | sort
  printf -- '--- tmux pane (tail) ---\n'
  TMUX_TMPDIR="$WORK/tmux" tmux capture-pane -p -t "firstmate:fm-$id" 2>/dev/null | tail -12
  printf -- '--- staged launch file (head) ---\n'
  launch=$(find "$WORK/tmp" "$WORK/shared" "$WORK/home/.cache" -maxdepth 5 -name 'launch.*.sh' -path "*fm-$id*" -print 2>/dev/null | head -1)
  [ -n "$launch" ] && head -6 "$launch"
  if [ "$DO_TEARDOWN" = yes ]; then
    printf -- '--- teardown ---\n'
    td=$(cd "$lab" && timeout 120 env TMPDIR="$WORK/tmp" HOME="$WORK/home" FM_HOME="$lab" \
      FM_CONFIG_OVERRIDE="$mate/config" FM_SKIP_SECONDMATE_INHERIT=1 FM_SKIP_SECONDMATE_SYNC=1 \
      TMUX_TMPDIR="$WORK/tmux" bash "$tree/bin/fm-teardown.sh" "$id" 2>&1)
    printf 'teardown exit=%s\n' "$?"
    printf '%s\n' "$td" | tail -8
    printf -- '--- per-task paths after teardown ---\n'
    find "$WORK/tmp" "$WORK/shared" "$WORK/home/.cache" -maxdepth 4 -name "fm-$id*" -print 2>/dev/null | sort
    printf '(empty above means the temp root and the staged launch directory are gone)\n'
  fi
  TMUX_TMPDIR="$WORK/tmux" tmux kill-server 2>/dev/null
  return 0
}

say 'host facts'
ls -ld /tmp; mount | grep -E ' /tmp ' || true
id

case "${ONLY:-all}" in
all)
  spawn_variant termux "$SRC" labtermuxmate termux
  spawn_variant scrubbed "$SRC" labscrubbedmate scrubbed
  spawn_variant shared "$SRC" labsharedmate shared
  spawn_variant prefix "$BASE_SRC" labprefixmate termux
  ;;
termux) spawn_variant termux "$SRC" labtermuxmate termux ;;
scrubbed) spawn_variant scrubbed "$SRC" labscrubbedmate scrubbed ;;
shared) spawn_variant shared "$SRC" labsharedmate shared ;;
prefix) spawn_variant prefix "$BASE_SRC" labprefixmate termux ;;
esac

say 'done'
