# >>> graft >>>
_graft_notify() {
  local state_file="${XDG_CACHE_HOME:-$HOME/.cache}/graft/state.map"
  [[ -f "$state_file" ]] || return
  local root worktree pid
  while IFS=$'\t' read -r root worktree pid; do
    [[ "$PWD" == "$root" && "$pid" != "-" ]] || continue
    # Watcher gone (reboot): 'graft list' restarts it from the saved state.
    kill -0 "$pid" 2>/dev/null || (graft list >/dev/null 2>&1 &)
    echo "graft running from the worktree $worktree"
  done < "$state_file"
}
autoload -Uz add-zsh-hook
add-zsh-hook chpwd _graft_notify
_graft_notify
# <<< graft <<<
