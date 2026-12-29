#!/usr/bin/env bash
# Installs the `graft` command and its zshrc hook, and checks/installs
# its dependencies (fswatch, rsync) on macOS and Linux.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${GRAFT_INSTALL_DIR:-$HOME/.local/bin}"
ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"
OS="$(uname -s)"

install_dep() {
  local name="$1"
  command -v "$name" >/dev/null 2>&1 && return 0

  echo "graft: '$name' is required but not installed."
  read -r -p "Install $name now? [y/N] " reply
  case "$reply" in
    [yY]*) ;;
    *)
      echo "Skipping $name — 'graft start' will fail without it. Install it manually later."
      return 1
      ;;
  esac

  if [[ "$OS" == "Darwin" ]]; then
    if ! command -v brew >/dev/null 2>&1; then
      echo "Homebrew not found. Install it from https://brew.sh, then run: brew install $name"
      return 1
    fi
    brew install "$name"
  elif [[ "$OS" == "Linux" ]]; then
    if command -v apt-get >/dev/null 2>&1; then
      sudo apt-get update && sudo apt-get install -y "$name"
    elif command -v dnf >/dev/null 2>&1; then
      sudo dnf install -y "$name"
    elif command -v yum >/dev/null 2>&1; then
      sudo yum install -y "$name"
    elif command -v pacman >/dev/null 2>&1; then
      sudo pacman -S --noconfirm "$name"
    elif command -v apk >/dev/null 2>&1; then
      sudo apk add "$name"
    else
      echo "Unrecognized package manager — install '$name' manually."
      return 1
    fi
  else
    echo "Unsupported OS '$OS' — install '$name' manually."
    return 1
  fi
}

MARKER="# >>> graft >>>"
END_MARKER="# <<< graft <<<"
hook_present() { [[ -f "$ZSHRC" ]] && grep -qF "$MARKER" "$ZSHRC"; }

# Replaces the existing hook block in $ZSHRC with this version's. Never edits
# in place: the new file is built aside and only copied over once it checks
# out, and the original is kept as $ZSHRC.graft-bak. Anything unexpected
# (missing, repeated or out-of-order markers) leaves $ZSHRC untouched.
update_hook() {
  local manual="Left $ZSHRC untouched — replace the graft block by hand with $REPO_DIR/zshrc-hook.sh"
  local starts ends tmp
  starts=$(grep -cxF "$MARKER" "$ZSHRC" || true)
  ends=$(grep -cxF "$END_MARKER" "$ZSHRC" || true)
  if [[ "$starts" != 1 || "$ends" != 1 ]]; then
    echo "Warning: expected exactly one graft block in $ZSHRC. $manual" >&2
    return 0
  fi
  tmp=$(mktemp)
  if ! awk -v s="$MARKER" -v e="$END_MARKER" -v hook="$REPO_DIR/zshrc-hook.sh" '
        $0 == s { while ((getline line < hook) > 0) print line; skip = 1; next }
        $0 == e && skip { skip = 0; replaced = 1; next }
        !skip { print }
        END { exit !(replaced && !skip) }
      ' "$ZSHRC" > "$tmp" || [[ ! -s "$tmp" ]]; then
    rm -f "$tmp"
    echo "Warning: could not rewrite the graft block. $manual" >&2
    return 0
  fi
  if cmp -s "$tmp" "$ZSHRC"; then
    echo "graft hook in $ZSHRC is already up to date"
  else
    cp -p "$ZSHRC" "$ZSHRC.graft-bak"
    # cat, not mv: keeps a symlinked .zshrc (dotfiles repo) and its permissions.
    cat "$tmp" > "$ZSHRC"
    echo "Updated graft hook in $ZSHRC (previous file saved as $ZSHRC.graft-bak)"
  fi
  rm -f "$tmp"
}

if [[ -e "$INSTALL_DIR/graft" ]] || hook_present; then
  read -r -p "graft is already installed. Overwrite it with this version? [y/N] " reply || reply=""
  case "$reply" in
    [yY]*) ;;
    *) echo "Keeping the existing install — nothing changed."; exit 0 ;;
  esac
fi

mkdir -p "$INSTALL_DIR"
install -m 755 "$REPO_DIR/bin/graft" "$INSTALL_DIR/graft"
echo "Installed graft to $INSTALL_DIR/graft"

case ":$PATH:" in
  *":$INSTALL_DIR:"*) ;;
  *) echo "Warning: $INSTALL_DIR is not on your PATH. Add it in your shell profile to run 'graft' directly." ;;
esac

install_dep fswatch || true
install_dep rsync || true

if hook_present; then
  update_hook
else
  { echo ""; cat "$REPO_DIR/zshrc-hook.sh"; } >> "$ZSHRC"
  echo "Added graft chpwd hook to $ZSHRC"
fi

echo
echo "Done. Run 'source $ZSHRC' (or open a new terminal), then:"
echo "  graft start        # from inside a worktree"
echo "  graft list"
echo "  graft stop [root]"
