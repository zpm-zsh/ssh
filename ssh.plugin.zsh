#!/usr/bin/env zsh
# Standarized $0 handling, following:
# https://zdharma-continuum.github.io/Zsh-100-Commits-Club/Zsh-Plugin-Standard.html
0="${${ZERO:-${0:#$ZSH_ARGZERO}}:-${(%):-%N}}"
0="${${(M)0:#/*}:-$PWD/$0}"

() {
  local dir=${ZSH_TMP_DIR:-${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/zsh-$UID}
  [[ -d $dir ]] || command mkdir -m 700 -p -- "$dir"

  local cache="$dir/ssh-hosts.zsh"
  local -a hosts watched
  local f stale=1

  # The cache records every file and directory the host list was built from.
  if [[ -O $dir && ! -L $dir && -f $cache ]]; then
    source "$cache"
    stale=0
    for f in $watched; do
      [[ $cache -nt $f ]] || { stale=1; break }
    done
    (( stale )) && hosts=() watched=()
  fi

  if (( stale )); then
    local -a queue=( ~/.ssh/config ) seen
    local kind arg
    while (( $#queue )); do
      f=$queue[1]
      queue=( ${queue[2,-1]} )
      (( $seen[(Ie)$f] )) && continue
      seen+=( $f )
      watched+=( $f )
      [[ -f $f ]] || continue
      # Include paths are relative to ~/.ssh and may contain globs
      awk '
        {
          sub(/#.*/, "")
          line = $0
          sub(/^[ \t]+/, "", line)
          if (!match(line, /^[A-Za-z]+/)) next
          kw = tolower(substr(line, RSTART, RLENGTH))
          rest = substr(line, RLENGTH + 1)
          sub(/^[ \t]*=?[ \t]*/, "", rest)
          n = split(rest, a, /[ \t]+/)
          for (i = 1; i <= n; i++) {
            if (a[i] == "") continue
            if (kw == "host" && a[i] !~ /^!/ && a[i] !~ /[*?]/ && tolower(a[i]) != "ignore") print "H", a[i]
            else if (kw == "include") print "I", a[i]
          }
        }' "$f" | while read -r kind arg; do
        if [[ $kind == H ]]; then
          hosts+=( $arg )
        else
          arg=${~arg}
          [[ $arg == /* ]] || arg=~/.ssh/$arg
          # A new file in an included directory must also invalidate the cache
          [[ ${arg:h} == *[][*?]* ]] || watched+=( ${arg:h} )
          queue+=( ${~arg}(N) )
        fi
      done
    done
    hosts=( ${(ou)hosts} )

    if [[ -O $dir && ! -L $dir ]]; then
      typeset -p hosts watched >| "$cache.$$" 2> /dev/null \
        && command mv -f -- "$cache.$$" "$cache"
    fi
  fi

  zstyle ':completion:*:hosts' hosts $hosts
}

zstyle ':completion:*:(ssh|scp|sshfs|mosh):*' sort false
zstyle ':completion:*:(ssh|scp|sshfs|mosh):*' format ' %F{yellow}-- %d --%f'

zstyle ':completion:*:(ssh|scp|rsync|sshfs|mosh):*' group-name ''
zstyle ':completion:*:(ssh|scp|rsync|sshfs|mosh):*' verbose yes

zstyle ':completion:*:(ssh|mosh):*' group-order users hosts-host users

zstyle ':completion:*:(scp|rsync|sshfs):*' group-order files all-files hosts-domain hosts-host hosts-ipaddr users
