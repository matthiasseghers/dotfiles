# shellcheck shell=bash
# SSH public-key discovery for scripts that need to select or sync agent keys.
# Sourced by bin/git-add-identity and bin/ssh-key-sync.
#
# Public keys are read from the SSH agent with `ssh-add -L`; private keys are
# never requested or written. Keys are matched by fingerprint, never by name.
# bash 3.2 compatible.

SSH_KEYS_AGENT_SOCKET=""
SSH_KEYS_AGENT_STATUS=0
SSH_KEYS_AGENT_OUTPUT=""
SSH_KEYS_AGENT_ERROR=""
SSH_KEYS_FP=()
SSH_KEYS_NAME=()
SSH_KEYS_LINE=()
SSH_KEYS_AGENT_FLAG=()
SSH_KEYS_FILES=()

# shellcheck disable=SC2088  # literal ~/ from ssh -G output
ssh_keys_resolve_agent_socket() {
  local out agent
  out="$(ssh -G github.com 2>/dev/null || true)"
  agent="$(printf '%s\n' "$out" | sed -n 's/^identityagent //p' | head -n 1)"
  case "$agent" in
    none) agent="" ;;
    ''|SSH_AUTH_SOCK) agent="${SSH_AUTH_SOCK:-}" ;;
    '~/'*) agent="$HOME/${agent#\~/}" ;;
  esac
  printf '%s' "$agent"
}

ssh_key_fingerprint_file() {
  local out
  out="$(ssh-keygen -lf "$1" 2>/dev/null)" || return 1
  out="$(printf '%s\n' "$out" | awk '{print $2; exit}')"
  [[ -n "$out" ]] || return 1
  printf '%s' "$out"
}

ssh_key_fingerprint_line() {
  local out
  out="$(printf '%s\n' "$1" | ssh-keygen -lf - 2>/dev/null)" || return 1
  out="$(printf '%s\n' "$out" | awk '{print $2; exit}')"
  [[ -n "$out" ]] || return 1
  printf '%s' "$out"
}

ssh_key_is_public_file() {
  local file="$1" first
  [[ -f "$file" && "$file" == *.pub ]] || return 1
  first="$(head -n 1 "$file" 2>/dev/null || true)"
  case "$first" in
    ssh-*|ecdsa-*|sk-ssh-*|sk-ecdsa-*) ;;
    *) return 1 ;;
  esac
  case "$first" in
    *'PRIVATE KEY'*) return 1 ;;
  esac
  ssh_key_fingerprint_file "$file" >/dev/null 2>&1
}

ssh_keys_find_group() {
  local fp="$1" i
  for ((i = 0; i < ${#SSH_KEYS_FP[@]}; i++)); do
    if [[ "${SSH_KEYS_FP[i]}" == "$fp" ]]; then
      printf '%s' "$i"
      return 0
    fi
  done
  return 1
}

ssh_keys_agent_list() {
  local socket="$1" out err pid rc elapsed=0 timeout
  timeout="${DOTFILES_SSH_AGENT_TIMEOUT:-60}"
  out="$(mktemp "${TMPDIR:-/tmp}/dotfiles-agent-out.XXXXXX")" || return 1
  err="$(mktemp "${TMPDIR:-/tmp}/dotfiles-agent-err.XXXXXX")" || { rm -f "$out"; return 1; }
  SSH_AUTH_SOCK="$socket" ssh-add -L >"$out" 2>"$err" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [[ "$elapsed" -ge "$timeout" ]]; then
      kill "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      SSH_KEYS_AGENT_STATUS=124
      SSH_KEYS_AGENT_OUTPUT=""
      SSH_KEYS_AGENT_ERROR="timed out after ${timeout}s waiting for the SSH agent"
      rm -f "$out" "$err"
      return 124
    fi
    sleep 1
    elapsed=$((elapsed + 1))
  done
  if wait "$pid"; then rc=0; else rc=$?; fi
  SSH_KEYS_AGENT_OUTPUT="$(cat "$out")"
  SSH_KEYS_AGENT_ERROR="$(cat "$err")"
  rm -f "$out" "$err"
  SSH_KEYS_AGENT_STATUS="$rc"
  return "$rc"
}

# Reset SSH_KEYS_* arrays and populate one group per unique fingerprint from
# the agent and local ~/.ssh/*.pub files. Returns 0 even when the agent is
# unavailable: callers inspect SSH_KEYS_AGENT_STATUS to explain that.
ssh_keys_discover() {
  SSH_KEYS_FP=()
  SSH_KEYS_NAME=()
  SSH_KEYS_LINE=()
  SSH_KEYS_AGENT_FLAG=()
  SSH_KEYS_FILES=()
  SSH_KEYS_AGENT_STATUS=0
  SSH_KEYS_AGENT_OUTPUT=""
  SSH_KEYS_AGENT_ERROR=""

  local socket line fp idx rest comment file first
  socket="$(ssh_keys_resolve_agent_socket)"
  # shellcheck disable=SC2034  # read by bin/ssh-key-sync and bin/git-add-identity
  SSH_KEYS_AGENT_SOCKET="$socket"
  if [[ -z "$socket" ]]; then
    SSH_KEYS_AGENT_STATUS=2
    SSH_KEYS_AGENT_ERROR="no SSH agent socket is configured"
  else
    ssh_keys_agent_list "$socket" || true
    if [[ "$SSH_KEYS_AGENT_STATUS" -eq 0 && -z "$SSH_KEYS_AGENT_OUTPUT" ]]; then
      SSH_KEYS_AGENT_STATUS=1
      SSH_KEYS_AGENT_ERROR="the SSH agent lists no keys"
    elif [[ "$SSH_KEYS_AGENT_STATUS" -eq 1 ]]; then
      case "$SSH_KEYS_AGENT_ERROR" in
        ''|*[Nn]o\ identities*|*'no keys'*) SSH_KEYS_AGENT_STATUS=1 ;;
        *) SSH_KEYS_AGENT_STATUS=2 ;;
      esac
    fi
  fi

  if [[ "$SSH_KEYS_AGENT_STATUS" -eq 0 ]]; then
    while IFS= read -r line; do
      [[ -n "$line" ]] || continue
      if ! fp="$(ssh_key_fingerprint_line "$line")"; then
        continue
      fi
      if idx="$(ssh_keys_find_group "$fp")"; then
        continue
      fi
      rest="${line#* }"
      comment=""
      if [[ "$rest" == *' '* ]]; then
        comment="${rest#* }"
      fi
      SSH_KEYS_FP+=("$fp")
      SSH_KEYS_NAME+=("$comment")
      SSH_KEYS_LINE+=("$line")
      SSH_KEYS_AGENT_FLAG+=("1")
      SSH_KEYS_FILES+=("")
    done <<< "$SSH_KEYS_AGENT_OUTPUT"
  fi

  if [[ -d "$HOME/.ssh" ]]; then
    while IFS= read -r -d '' file; do
      ssh_key_is_public_file "$file" || continue
      if ! fp="$(ssh_key_fingerprint_file "$file")"; then
        continue
      fi
      first="$(head -n 1 "$file" 2>/dev/null || true)"
      rest="${first#* }"
      comment=""
      if [[ "$rest" == *' '* ]]; then
        comment="${rest#* }"
      fi
      if idx="$(ssh_keys_find_group "$fp")"; then
        :
      else
        idx="${#SSH_KEYS_FP[@]}"
        if [[ -n "$comment" ]]; then
          SSH_KEYS_NAME+=("$comment")
        else
          SSH_KEYS_NAME+=("$(basename "$file")")
        fi
        SSH_KEYS_FP+=("$fp")
        SSH_KEYS_LINE+=("$first")
        SSH_KEYS_AGENT_FLAG+=("0")
        SSH_KEYS_FILES+=("")
      fi
      if [[ -n "${SSH_KEYS_FILES[idx]}" ]]; then
        SSH_KEYS_FILES[idx]="${SSH_KEYS_FILES[idx]}"$'\n'"$file"
      else
        SSH_KEYS_FILES[idx]="$file"
      fi
    done < <(find "$HOME/.ssh" -maxdepth 1 -type f -name '*.pub' -print0 | sort -z)
  fi
  return 0
}

ssh_keys_agent_error() {
  if [[ -n "$SSH_KEYS_AGENT_ERROR" ]]; then
    printf '%s' "$SSH_KEYS_AGENT_ERROR"
  elif [[ "$SSH_KEYS_AGENT_STATUS" -eq 1 ]]; then
    printf 'the SSH agent offers no keys'
  elif [[ "$SSH_KEYS_AGENT_STATUS" -eq 124 ]]; then
    printf 'timed out waiting for the SSH agent'
  else
    printf 'ssh-add failed (status %s)' "$SSH_KEYS_AGENT_STATUS"
  fi
}

ssh_key_slug_from_name() {
  local slug
  slug="$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed -E 's/[^a-z0-9]+/_/g; s/^_+//; s/_+$//')"
  if [[ "${#slug}" -gt 40 ]]; then
    slug="${slug:0:40}"
    slug="${slug%_}"
  fi
  printf '%s' "$slug"
}

ssh_key_fallback_slug() {
  local fp
  fp="${1#SHA256:}"
  fp="$(printf '%s' "$fp" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -cd 'a-z0-9')"
  fp="${fp:0:12}"
  [[ -n "$fp" ]] || fp="key"
  printf 'ssh_%s' "$fp"
}

# Print a free ~/.ssh/id_<name>.pub path, never an existing path.
ssh_key_new_pub_path() {
  local name="$1" fp="$2" slug candidate i=1 dir="$HOME/.ssh"
  slug="$(ssh_key_slug_from_name "$name")"
  if [[ -z "$slug" ]]; then
    slug="$(ssh_key_fallback_slug "$fp")"
  fi
  candidate="$dir/id_${slug}.pub"
  while [[ -e "$candidate" || -L "$candidate" ]]; do
    i=$((i + 1))
    candidate="$dir/id_${slug}_${i}.pub"
  done
  printf '%s' "$candidate"
}

ssh_key_prepare_ssh_dir() {
  local dir="$HOME/.ssh"
  if [[ ! -d "$dir" ]]; then
    mkdir -p "$dir" || return 1
  fi
  chmod 700 "$dir" || return 1
}

# Write a public key without ever overwriting an existing path (noclobber).
ssh_key_write_pub_file() {
  local path="$1" line="$2"
  if ! ( set -C; umask 022; printf '%s\n' "$line" > "$path" ) 2>/dev/null; then
    return 1
  fi
  chmod 644 "$path" 2>/dev/null || true
  return 0
}

ssh_key_create_pub_file() {
  local name="$1" fp="$2" line="$3" path
  ssh_key_prepare_ssh_dir || return 1
  path="$(ssh_key_new_pub_path "$name" "$fp")" || return 1
  ssh_key_write_pub_file "$path" "$line" || return 1
  printf '%s' "$path"
}
