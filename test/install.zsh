#!/usr/bin/env zsh
# Installer: confirms before overwriting, swaps the hook block safely.
# Runs against a throwaway home (ZDOTDIR / GRAFT_INSTALL_DIR), never the real one.
# Run: zsh test/install.zsh   (needs fswatch and rsync already installed)
set -e
R="${0:A:h}/.."
T=$(mktemp -d)
export ZDOTDIR="$T" GRAFT_INSTALL_DIR="$T/bin"
trap 'rm -rf "$T"' EXIT
Z="$T/.zshrc"

check() { [[ "$2" == "$3" ]] || { echo "FAIL: $1 (got '$2', want '$3')"; exit 1; }; }
old_rc() { print -l 'before' '# >>> graft >>>' 'OLDHOOK' '# <<< graft <<<' 'after' > "$Z"; }

# Fresh install: no prompt, hook appended.
"$R/install.sh" </dev/null >/dev/null
check "binary installed" "$(cmp -s "$R/bin/graft" "$T/bin/graft" && echo same)" "same"
check "hook appended" "$(grep -c '>>> graft' "$Z")" "1"

# Already installed, answer no: nothing changes.
old_rc; echo stale > "$T/bin/graft"
echo n | "$R/install.sh" >/dev/null
check "no keeps binary" "$(<"$T/bin/graft")" "stale"
check "no keeps hook" "$(grep -c OLDHOOK "$Z")" "1"

# Answer yes: binary and hook block replaced, the rest of .zshrc kept, backup left.
echo y | "$R/install.sh" >/dev/null
check "yes updates binary" "$(cmp -s "$R/bin/graft" "$T/bin/graft" && echo same)" "same"
check "old hook gone" "$(grep -c OLDHOOK "$Z" || true)" "0"
check "one hook block" "$(grep -c '>>> graft' "$Z")" "1"
check "surroundings kept" "$(head -1 "$Z") $(tail -1 "$Z")" "before after"
check "hook matches repo" "$(sed -n '/>>> graft/,/<<< graft/p' "$Z")" "$(<"$R/zshrc-hook.sh")"
check "backup has old hook" "$(grep -c OLDHOOK "$Z.graft-bak")" "1"

# Broken block (no end marker): .zshrc is left exactly as it was.
print -l 'before' '# >>> graft >>>' 'OLDHOOK' 'after' > "$Z"; cp "$Z" "$T/want"
echo y | "$R/install.sh" >/dev/null 2>&1
check "broken block untouched" "$(cmp -s "$Z" "$T/want" && echo same)" "same"

# Symlinked .zshrc stays a symlink and its target is updated.
old_rc; mv "$Z" "$T/real"; ln -s "$T/real" "$Z"
echo y | "$R/install.sh" >/dev/null
check "symlink kept" "$([[ -L "$Z" ]] && echo link)" "link"
check "target updated" "$(grep -c OLDHOOK "$T/real" || true)" "0"
echo "PASS"
