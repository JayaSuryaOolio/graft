#!/usr/bin/env zsh
# Ignored root files (node_modules) survive start, a sync and stop.
# Run: zsh test/ignored.zsh   (needs git, fswatch, rsync)
set -e
G="${0:A:h}/../bin/graft"
T=$(mktemp -d)
export XDG_CACHE_HOME="$T/cache"
trap 'cd /; (cd "$T/w1" 2>/dev/null && $G stop >/dev/null 2>&1); rm -rf "$T"' EXIT

check() { [[ "$2" == "$3" ]] || { echo "FAIL: $1 (got '$2', want '$3')"; exit 1; }; }

git init -q "$T/main" && cd "$T/main"
print 'node_modules/' > .gitignore; echo base > f
git add . && git -c user.email=t@t -c user.name=t commit -qm i
git worktree add -q ../w1 -b b1
mkdir node_modules && echo pkg > node_modules/p
echo new > ../w1/f

(cd ../w1 && $G start >/dev/null)
check "start keeps node_modules" "$(<node_modules/p)" "pkg"
echo live > ../w1/f; sleep 1.5
check "sync ran" "$(<f)" "live"
check "sync keeps node_modules" "$(<node_modules/p)" "pkg"

(cd ../w1 && $G stop >/dev/null)
check "stop keeps node_modules" "$(<node_modules/p)" "pkg"
echo "PASS"
