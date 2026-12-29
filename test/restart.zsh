#!/usr/bin/env zsh
# Restart behaviour: watchers die (reboot), state stays, next graft call revives.
# Run: zsh test/restart.zsh   (needs git, fswatch, rsync)
set -e
G="${0:A:h}/../bin/graft"
T=$(mktemp -d)
export XDG_CACHE_HOME="$T/cache"
trap 'cd /; (cd "$T/w2" 2>/dev/null && $G stop >/dev/null 2>&1); (cd "$T/w1" 2>/dev/null && $G stop >/dev/null 2>&1); rm -rf "$T"' EXIT

check() { [[ "$2" == "$3" ]] || { echo "FAIL: $1 (got '$2', want '$3')"; exit 1; }; }

git init -q "$T/main" && cd "$T/main"
echo base > f && git add f && git -c user.email=t@t -c user.name=t commit -qm i
git worktree add -q ../w1 -b b1 && git worktree add -q ../w2 -b b2
(cd ../w1 && $G start >/dev/null)
(cd ../w2 && $G start >/dev/null)

# Simulate a reboot: kill the watcher behind graft's back.
pid=$(cut -f3 "$XDG_CACHE_HOME/graft/state.map" | tail -1)
pkill -KILL -P "$pid"; kill -KILL "$pid"; sleep 0.3

out=$($G list)
check "both rows kept" "$(print -r -- "$out" | wc -l | tr -d ' ')" "2"
check "w1 still paused" "$(print -r -- "$out" | grep -c paused)" "1"
check "w2 revived" "$(print -r -- "$out" | grep -c 'w2  (pid')" "1"
echo after-reboot > ../w2/f; sleep 1.5
check "revived watcher live" "$(<f)" "after-reboot"

(cd ../w2 && $G stop >/dev/null)
(cd ../w1 && $G stop >/dev/null)
check "root restored" "$(<f)" "base"
echo "PASS"
