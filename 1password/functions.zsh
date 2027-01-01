# 1Password backup for machine-local files (optional): secrets plus the
# folder-scoped git identities, which are not secrets but are equally
# annoying to rebuild by hand. Loaded only when the `op` CLI is installed.
# These files never go into Mackup or the dotfiles repo - they travel as
# one tgz Document.

(( $+commands[op] )) || return

# The file list lives in script/lib/machine-local.sh, shared with
# bin/dot-doctor so the two cannot drift.
_machine_local_lib="${${(%):-%x}:A:h:h}/script/lib/machine-local.sh"
if [[ ! -r $_machine_local_lib ]]; then
  print -u2 "1password: missing $_machine_local_lib - cannot determine backup targets"
  return 1
fi
source "$_machine_local_lib"
unset _machine_local_lib

typeset -ga _local_backup_files=(${=dotfiles_backup_files})
typeset -ga _local_backup_globs=(${=dotfiles_backup_globs})

# Print existing files matched by $_local_backup_globs, relative to $HOME.
_local_backup_glob_matches () {
  setopt local_options null_glob
  local g p
  for g in $_local_backup_globs; do
    for p in $HOME/$~g; do
      [[ -f $p ]] && print -r -- ${p#$HOME/}
    done
  done
}

# Print every backup target that currently exists, relative to $HOME.
_local_backup_present () {
  local f
  for f in $_local_backup_files; do
    [[ -f $HOME/$f ]] && print -r -- $f
  done
  _local_backup_glob_matches
}

# Pack the files that exist into one tgz Document in 1Password.
local-backup () {
  setopt local_options local_traps
  local -a present=("${(@f)$(_local_backup_present)}")
  # (@f) keeps one empty element when the helper prints nothing.
  present=(${present:#})
  if (( ! $#present )); then
    print -u2 "local-backup: no machine-local files found, nothing to do"
    return 1
  fi
  # The default title carries this machine's hostname: a rename after a
  # backup orphans that Document, so local-restore then needs the old title.
  local title="${DOTFILES_BACKUP_NAME:-dotfiles: $(scutil --get LocalHostName)}"
  local archive listing expected actual
  archive="$(mktemp "${TMPDIR:-/tmp}/dotfiles-local-backup.XXXXXX")" || {
    print -u2 "local-backup: could not create a temporary archive"
    return 1
  }
  trap 'rm -f -- "$archive"; trap - INT; kill -INT $$' INT
  trap 'rm -f -- "$archive"; trap - HUP; kill -HUP $$' HUP
  trap 'rm -f -- "$archive"; trap - TERM; kill -TERM $$' TERM
  {
    print "local-backup: packing ${present[*]}"
    # Build and verify the archive before it can replace the existing Document:
    # a failed tar in the old pipe could silently leave a truncated backup.
    if ! tar -czf "$archive" -C "$HOME" -- "${present[@]}"; then
      print -u2 "local-backup: tar failed - nothing was uploaded"
      return 1
    fi
    if ! gzip -t "$archive"; then
      print -u2 "local-backup: archive failed gzip integrity check - nothing was uploaded"
      return 1
    fi
    if ! listing="$(tar -tzf "$archive")"; then
      print -u2 "local-backup: archive could not be read back - nothing was uploaded"
      return 1
    fi
    expected="$(print -rl -- "${present[@]}" | LC_ALL=C sort)"
    actual="$(print -r -- "$listing" | LC_ALL=C sort)"
    if [[ "$actual" != "$expected" ]]; then
      print -u2 "local-backup: archive contents do not match the packed files - nothing was uploaded"
      return 1
    fi
    local -a op_cmd
    if op item get "$title" >/dev/null 2>&1; then
      op_cmd=(op document edit "$title" - --file-name machine-local.tgz)
    else
      op_cmd=(op document create - --title "$title" --file-name machine-local.tgz)
    fi
    if ! "$op_cmd[@]" < "$archive"; then
      print -u2 "local-backup: 1Password upload failed - no new backup was saved"
      return 1
    fi
    print "local-backup: backed up ${#present} file(s) to '$title'"
  } always {
    rm -f -- "$archive"
  }
}

_local_same_pub_key () {
  local a="$1" b="$2" fa fb
  fa="$(ssh-keygen -lf "$a" 2>/dev/null | awk '{print $2; exit}')" || return 1
  fb="$(ssh-keygen -lf "$b" 2>/dev/null | awk '{print $2; exit}')" || return 1
  [[ -n $fa && $fa == $fb ]]
}

# A restored member must be one of the regular files listed in
# script/lib/machine-local.sh. The slash count stops a wildcard from matching
# across directories (for example .ssh/nested/key.pub against .ssh/*.pub).
_local_restore_allowed_member () {
  local member="$1" pattern member_slashes pattern_slashes
  for pattern in $_local_backup_files; do
    [[ $member == "$pattern" ]] && return 0
  done
  for pattern in $_local_backup_globs; do
    [[ $member == ${~pattern} ]] || continue
    member_slashes="${member//[^\/]/}"
    pattern_slashes="${pattern//[^\/]/}"
    [[ ${#member_slashes} -eq ${#pattern_slashes} ]] && return 0
  done
  return 1
}

# Restore a backup Document into $HOME (default: this machine's title;
# pass another machine's title to restore that backup instead).
# Existing files are kept when identical (or the same SSH public key);
# any other conflict stops the restore before anything is written.
local-restore () {
  setopt local_options local_traps
  local title="${1:-${DOTFILES_BACKUP_NAME:-dotfiles: $(scutil --get LocalHostName)}}"
  local archive tmpdir="" listing tar_types member type_line target temp_member
  local -a entries=() type_lines=() missing=() kept=() conflicts=() invalid=()
  archive="$(mktemp "${TMPDIR:-/tmp}/dotfiles-local-restore.XXXXXX")" || {
    print -u2 "local-restore: could not create a temporary archive"
    return 1
  }
  trap 'rm -f -- "$archive"; if [[ -n $tmpdir ]]; then rm -rf -- "$tmpdir"; fi; trap - INT; kill -INT $$' INT
  trap 'rm -f -- "$archive"; if [[ -n $tmpdir ]]; then rm -rf -- "$tmpdir"; fi; trap - HUP; kill -HUP $$' HUP
  trap 'rm -f -- "$archive"; if [[ -n $tmpdir ]]; then rm -rf -- "$tmpdir"; fi; trap - TERM; kill -TERM $$' TERM
  {
    tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-local-restore.XXXXXX")" || {
      print -u2 "local-restore: could not create a temporary directory"
      return 1
    }
    if ! op document get "$title" > "$archive"; then
      print -u2 "local-restore: could not download '$title' from 1Password"
      return 1
    fi
    if ! gzip -t "$archive"; then
      print -u2 "local-restore: downloaded archive failed the gzip integrity check"
      return 1
    fi
    if ! listing="$(tar -tzf "$archive")"; then
      print -u2 "local-restore: downloaded archive could not be read"
      return 1
    fi
    if ! tar_types="$(tar -tvzf "$archive" 2>/dev/null)"; then
      print -u2 "local-restore: downloaded archive could not be read"
      return 1
    fi
    entries=("${(@f)listing}")
    type_lines=("${(@f)tar_types}")
    if (( ${#type_lines} != ${#entries} )); then
      print -u2 "local-restore: archive contains entries that are not regular files"
      print -u2 "Nothing was restored."
      return 1
    fi
    for type_line in "${type_lines[@]}"; do
      if [[ $type_line != -* ]]; then
        print -u2 "local-restore: archive contains entries that are not regular files"
        print -u2 "Nothing was restored."
        return 1
      fi
    done

    temp_member="$tmpdir/member"
    for member in "${entries[@]}"; do
      [[ -n $member ]] || continue
      if [[ $member == /* || $member == .. || $member == ../* || $member == */../* || $member == */.. ]] ||
        ! _local_restore_allowed_member "$member"; then
        invalid+=("$member")
        continue
      fi
      target="$HOME/$member"
      if [[ -e $target || -L $target ]]; then
        if ! tar -xzOf "$archive" -- "$member" > "$temp_member"; then
          invalid+=("$member")
          continue
        fi
        if [[ -f $target ]] && cmp -s "$target" "$temp_member"; then
          kept+=("$member (identical)")
        elif [[ $member == *.pub && -f $target ]] && _local_same_pub_key "$target" "$temp_member"; then
          kept+=("$member (same key)")
        else
          conflicts+=("$member")
        fi
      else
        missing+=("$member")
      fi
    done

    if (( $#invalid > 0 )); then
      print -u2 "local-restore: archive contains unsafe or unreadable entries: ${invalid[*]}"
      print -u2 "Nothing was restored."
      return 1
    fi
    if (( $#conflicts > 0 )); then
      print -u2 "local-restore: refusing to overwrite conflicting files: ${conflicts[*]}"
      print -u2 "Move them aside and re-run; nothing was restored."
      return 1
    fi

    print "local-restore: restoring $title"
    if (( $#missing > 0 )); then
      if ! tar -xzf "$archive" -C "$HOME" -- "${missing[@]}"; then
        print -u2 "local-restore: extraction failed"
        return 1
      fi
    fi
    for member in "${missing[@]}"; do
      [[ -f "$HOME/$member" ]] && chmod 600 "$HOME/$member"
    done
    [[ -d "$HOME/.ssh" ]] && chmod 700 "$HOME/.ssh"
    if (( $#missing > 0 )); then
      print "local-restore: restored: ${missing[*]}"
    fi
    if (( $#kept > 0 )); then
      print "local-restore: already present, kept: ${kept[*]}"
    fi
    return 0
  } always {
    rm -f -- "$archive"
    if [[ -n $tmpdir ]]; then
      rm -rf -- "$tmpdir"
    fi
  }
}
