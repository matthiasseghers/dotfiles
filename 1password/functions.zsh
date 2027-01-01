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
  print "local-backup: packing ${present[*]}"
  # Build and verify the archive before it can replace the existing Document:
  # a failed tar in the old pipe could silently leave a truncated backup.
  if ! tar -czf "$archive" -C "$HOME" "${present[@]}"; then
    print -u2 "local-backup: tar failed - nothing was uploaded"
    rm -f "$archive"
    return 1
  fi
  if ! gzip -t "$archive"; then
    print -u2 "local-backup: archive failed gzip integrity check - nothing was uploaded"
    rm -f "$archive"
    return 1
  fi
  if ! listing="$(tar -tzf "$archive")"; then
    print -u2 "local-backup: archive could not be read back - nothing was uploaded"
    rm -f "$archive"
    return 1
  fi
  expected="$(print -rl -- "${present[@]}" | LC_ALL=C sort)"
  actual="$(print -r -- "$listing" | LC_ALL=C sort)"
  if [[ "$actual" != "$expected" ]]; then
    print -u2 "local-backup: archive contents do not match the packed files - nothing was uploaded"
    rm -f "$archive"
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
    rm -f "$archive"
    return 1
  fi
  rm -f "$archive"
  print "local-backup: backed up ${#present} file(s) to '$title'"
}

# Restore a backup Document into $HOME (default: this machine's title;
# pass another machine's title to restore that backup instead).
# Refuses to overwrite existing files - move them aside first.
local-restore () {
  local title="${1:-${DOTFILES_BACKUP_NAME:-dotfiles: $(scutil --get LocalHostName)}}"
  local f tar_status=0
  local -a existing=()
  local -a globbed=("${(@f)$(_local_backup_glob_matches)}")
  for f in $_local_backup_files; do
    [[ -e $HOME/$f ]] && existing+=("$f")
    mkdir -p "$HOME/${f:h}"
  done
  # Identity files are already in $HOME; only existing ones can conflict.
  for f in ${globbed:#}; do existing+=("$f"); done
  if (( $#existing )); then
    print -u2 "local-restore: refusing to overwrite: ${existing[*]} - move aside and re-run"
    return 1
  fi
  print "local-restore: restoring $title"
  op document get "$title" | tar -xzkf - -C "$HOME"
  tar_status=$?
  # $pipestatus[1] is op's exit status; without this a failed `op document
  # get` would look like a successful (empty) restore, because bsdtar
  # exits 0 on empty input.
  (( pipestatus[1] )) && tar_status=$pipestatus[1]
  # Recompute the glob matches: on a fresh machine nothing matched before
  # the extraction, so the pre-restore list would miss the restored files.
  local -a restored=("${(@f)$(_local_backup_glob_matches)}")
  for f in $_local_backup_files ${restored:#}; do
    [[ -f $HOME/$f ]] && chmod 600 "$HOME/$f"
  done
  # The mkdir -p above creates ~/.ssh at the umask default; ssh wants 700.
  [[ -d $HOME/.ssh ]] && chmod 700 "$HOME/.ssh"
  return $tar_status
}
