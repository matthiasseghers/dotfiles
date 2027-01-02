# dotfiles

Personal dotfiles for a Python development environment on macOS (PHP tooling lives in the optional `work` [app group](#app-groups)). Built on [holman's dotfiles](https://github.com/holman/dotfiles) - topic-centric, `.symlink` convention, auto-loading `.zsh` files. See [credits](#credits).

> [!WARNING]
> These are my personal dotfiles, tuned to my machines and workflow - not a framework, and not supported as one. "Works on my machine" is literal: read [what this assumes](#what-this-assumes) before running `script/bootstrap`, and fork the repo rather than adapting your machine to it.

**TL;DR** - fresh install, in order:

1. Clone, create `~/.localgroups`, run `script/bootstrap` - [full order](#after-a-fresh-install)
2. Sign in to 1Password, enable the SSH agent and CLI, then `local-restore`
3. Point `~/Mackup` at a synced folder, let sync finish, then `mackup restore` - never `mackup link`
4. `atuin login`, `pre-commit install`, `dot-doctor`; moving machines? [old machine first](#moving-to-a-new-mac)

## what this assumes

- **macOS** (Apple Silicon or Intel) with Xcode Command Line Tools, and **zsh** as the login shell. Apple Silicon runs Homebrew end to end; legacy Intel Macs use MacPorts for CLI tools ([details below](#intel-macs))
- **1Password** is recommended but optional: it provides the SSH agent and, with the CLI, `local-backup` / `local-restore`. Without it you need another password manager for the machine-local files below
- **`sudo` and consent to macOS defaults**: bootstrap needs admin rights for the hostname fix, `macos/set-defaults.sh` changes Finder, Dock, keyboard and trackpad settings, and `macos/set-security-defaults.sh` asks once for the login password (a declined or non-interactive run only prints the manual command) so a password is required immediately after screen lock

### Intel Macs

This setup intentionally uses **Homebrew on Apple Silicon** and **MacPorts on legacy Intel**. Shared scripts select the package manager through `script/lib/platform.sh`; manager-specific install and update commands live under `homebrew/` and `macports/`. The topic-based configuration remains independent of that choice.

```mermaid
flowchart TD
    A[Start dotfiles setup] --> B{Detect macOS architecture}
    B -->|Apple Silicon| C[Homebrew]
    B -->|Intel| D[MacPorts]
    B -->|Other| E[No package manager]
    C --> F[Install or update Homebrew packages]
    D --> G[Install or update MacPorts packages]
    E --> H[Continue with shared dotfiles setup]
    F --> H
    G --> H
```

- **Fresh Intel Mac**: install Apple's Command Line Tools (`xcode-select --install`), install MacPorts using its [official macOS installer](https://www.macports.org/install.php), open a new terminal, then run `dot`. MacPorts itself is a manual prerequisite; `dot` updates it and installs the packages from `Portsfile` and any selected `Portsfile.<group>` using normal `sudo` prompts.
- MacPorts does not provide Homebrew casks. `script/bootstrap` prints the cask entries from the shared Brewfiles and selected group for manual installation of GUI apps and the 1Password CLI.
- The Intel work group installs PHP from `Portsfile.work`; install Composer separately using the [official PHAR instructions](https://getcomposer.org/download/) into `~/.local/bin`. `marp-cli` is a documented npm exception; `spaceman-diff` is an optional tool without a suitable MacPorts port.
- Maintain `Portsfile` alongside shared formulae in `Brewfile`, and `Portsfile.<group>` alongside `Brewfile.<group>`. `bash script/check-portsfile` checks that every Brewfile formula has a MacPorts equivalent or a documented `@skip` exception, and flags stale MacPorts entries too; use `@map` when the MacPorts port has a different name. It reports drift rather than trying to synchronize package managers automatically.

CI runs platform-detection tests and the Brewfile/Portsfile coverage check, plus macOS smoke checks on Apple Silicon and Intel runners. The full Homebrew bundle install remains an Apple Silicon test. CI verifies the scripted paths; it does not replace testing on the actual machines.

## stack

- **Shell**: zsh with [Starship](https://starship.rs), [Atuin](https://atuin.sh) history sync, [zoxide](https://github.com/ajeetdsouza/zoxide) / [fzf](https://github.com/junegunn/fzf) navigation, [git-delta](https://github.com/dandavison/delta) diffs
- **Tooling**: [mise](https://mise.jdx.dev) for per-project Python and Node, [OrbStack](https://orbstack.dev) for Docker, VS Code (a `vim/` config ships too), Ghostty; PHP versions via [PHP Monitor](https://phpmon.app) in the `work` group. **State**: 1Password SSH agent (no key files on disk) and [Mackup](https://github.com/lra/mackup) copy-mode app settings; the Brewfiles are the full tool list

## structure

- **`topic/*.zsh`** - loaded automatically into every shell session
- **`topic/path.zsh`** / **`topic/completion.zsh`** - loaded first / last, for `$PATH` setup and autocomplete
- **`topic/*.symlink`** / **`topic/config/**`** - symlinked into `$HOME` / `~/.config/<topic>/` by `script/bootstrap`, with the config path structure and original name kept (`atuin/config/config.toml` → `~/.config/atuin/config.toml`), so editor tooling still validates them
- **`topic/install.sh`** - run by `script/install` for actual software installation

## install

> [!IMPORTANT]
> **On an Intel Mac?** Use MacPorts for CLI tools and install GUI apps manually - see [Intel Macs](#intel-macs).

```sh
git clone https://github.com/matthiasseghers/dotfiles.git ~/dotfiles
cd ~/dotfiles
cp system/localgroups.example ~/.localgroups   # then uncomment what this machine wants
${EDITOR:-vi} ~/.localgroups
script/bootstrap
```

Create `~/.localgroups` **before** the first bootstrap: it tells `script/install` which app group this machine wants. Apple Silicon installs the shared `Brewfile` and that group's `Brewfile.<group>`; Intel installs `Portsfile` and the matching `Portsfile.<group>`. Leave it with no active line for shared packages only.

> **Fresh Mac**: a new Mac has no `git` yet. Running `git clone` triggers the Xcode Command Line Tools install prompt - accept it, wait for the install to finish, then re-run the clone. The repo can be cloned anywhere - `$ZSH` is resolved dynamically from the symlink.

`script/bootstrap` prompts for your git identity, symlinks every `*.symlink` and `topic/config/**` file (conflicts ask `[s]kip / [o]verwrite / [b]ackup`), applies macOS defaults, and installs dependencies. The full fresh-machine order is in [after a fresh install](#after-a-fresh-install).

> **After bootstrap, switch the remote to SSH.** `dot` only auto-pulls SSH remotes, so the HTTPS clone above never updates itself:
> ```sh
> git -C ~/dotfiles remote set-url origin git@github.com:matthiasseghers/dotfiles.git
> ```
> Do this once the 1Password SSH agent works ([step 2](#after-a-fresh-install)) - a fresh Mac has no key yet, which is why the clone is HTTPS.

> **Fresh-install caveat**: the `work` group's `phpmon` cask declares `trusted: true`. Homebrew 6.0 refuses formulae and casks from untrusted taps; that declaration grants the trust automatically, and the base `Brewfile` sticks to always-trusted homebrew-core.

## after a fresh install

1. Install Xcode Command Line Tools and clone the repo ([install](#install)), create `~/.localgroups` **before** `script/bootstrap`, then run it - bootstrap's effects are covered in [install](#install); on Intel, use the [MacPorts manual order](#intel-macs)
2. Open 1Password (installed by the Brewfile), sign in, and enable the SSH agent and CLI integration: Settings → Developer → *Use the SSH agent* + *Connect with 1Password CLI*. If `op account list` is empty, run `op account add` once (browser sign-in) so `local-restore` can use the CLI
3. `local-restore` (if you have a backup) - brings back the 1Password bundle: `~/.localrc`, the SSH overrides, the Atuin key, `.ssh/*.pub` and the git identity files (needs step 2's CLI integration). Without a backup, continue with the next steps; bootstrap already created the primary identity
4. `ssh-key-sync --dry-run` then `ssh-key-sync` (optional) - creates any missing `~/.ssh/*.pub` files from the public keys offered by the 1Password SSH agent. Without a backup this is useful if `~/.ssh/config.local` refers to a key file; `git-identity` also creates a missing file when you pick a key
5. Configure or check folder-scoped identities: run `bin/git-identity` for each identity (it prompts for a folder and an SSH key); if `local-restore` brought them back, run `bin/git-identity validate`
6. Switch the git remote to SSH so `dot` can pull (see [install](#install))
7. Recreate the Mackup storage link **before** restoring - a fresh machine has no `~/Mackup`, and `mackup restore` would silently create a local-only one:
   ```sh
   mkdir -p "<synced-folder>/Mackup"
   ln -s "<synced-folder>/Mackup" "$HOME/Mackup"
   ```
   See [app settings](#app-settings-mackup) for the provider paths. On your old machine this link must already exist before `mackup backup`
8. Sign in to your sync service, let it finish syncing, then run `mackup restore` - never `mackup link`
9. `atuin login`, `pre-commit install`, `dot-doctor` - history sync (the key came back in step 3), the lint hooks, then the health check

## staying up to date

Run `dot` periodically (it's on your `$PATH` via `bin/`). It pulls the dotfiles repo (skipped if you have uncommitted changes **or if the remote is HTTPS** - see [install](#install)), updates the selected package manager (Homebrew on Apple Silicon; `sudo port selfupdate && sudo port upgrade outdated` on Intel, with normal sudo prompts) and installs anything new from the `Brewfile` and selected `Brewfile.<group>`, or `Portsfile` and selected `Portsfile.<group>` on Intel, plus the topic `install.sh` scripts. `dot -e` opens the dotfiles directory in your editor.

## app groups

Apps are split across plain Brewfiles - one shared file every Mac gets, plus one file per optional group:

| File | Contents |
|---|---|
| `Brewfile` | Shared CLI tools + apps (every Mac) |
| `Brewfile.work` | PHP tooling, work apps |
| `Brewfile.personal` | Games, media, personal apps |

Pick your group per machine in `~/.localgroups` (names, space- or comma-separated; all uncommented lines combine) - a single `work` is enough. `system/localgroups.example` is a commented template.

- **Lifecycle**: no active line (no file, empty file, everything commented) installs the shared `Brewfile` on Apple Silicon or `Portsfile` on Intel; adding a group later is "edit the file, run `dot`"; **nothing is ever uninstalled automatically**, so removing an app from a package list leaves it on disk. Typos in the selection are reported by `dot` (via `script/install`) and `dot-doctor` before anything is installed. `DOTFILES_GROUPS="work" dot` overrides one run (CI uses it)
- **New group**: create `Brewfile.<name>` in the repo root; add `Portsfile.<name>` when that group needs Intel CLI packages. Each app appears in exactly one Brewfile, enforced by the `no-duplicate-brewfile-entries` pre-commit hook, and taps sit in the same file as the formulae/casks that need them

## machine-specific config

These files are per machine and **never committed**:

| File | Purpose | How it comes back after a reinstall |
|---|---|---|
| `~/.gitconfig.local` | Primary git identity (name + email) | `script/bootstrap` prompt |
| `~/.gitconfig.identities` (+ `~/.gitconfig-*`) | Folder-scoped git identities (`includeIf` rules and SSH key choice) | `local-restore` (backed up), or `bin/git-identity` |
| `~/.ssh/config.default` | Default `github.com` key outside identity folders | `local-restore`, or `git identity default` |
| `~/.ssh/*.pub` | Public keys used by SSH; private keys stay in 1Password | `local-restore`, `ssh-key-sync`, or the `git-identity` key picker |
| `$HOME/.ssh/config.local` | Machine-specific SSH hosts/overrides | `local-restore`, or your own password manager |
| `~/.localgroups` | App group for this machine (`work`, `personal`, …) | you create it: `cp system/localgroups.example ~/.localgroups` - **not backed up** |
| `~/.localrc` | Machine-specific shell config (secrets, env) | `local-restore`, or your own password manager (template: `system/localrc.example`) |
| `~/.config/mackup/mackup.cfg` | Mackup storage + app whitelist (linked from `mackup/config/mackup.cfg`) | comes with the repo; per-machine storage via a symlinked `~/Mackup` |
| `~/.local/share/atuin/key` | Atuin history-sync encryption key | `local-restore`, or your own password manager |

> **Where `~/.localrc` stops**: it is sourced *before* the repo's `*.zsh` files (`zsh/zshrc.symlink:8`), so it is the right place for environment variables and secrets - but an alias or function defined there loses to the repo's own. For a permanent behaviour change, edit the repo (fork it) instead.

## app settings (Mackup)

[Mackup](https://github.com/lra/mackup) backs up **app-written** settings and data (preferences, databases, save files) to a synced folder. Dotfiles own hand-written plain-text config (anything in this repo); Mackup owns app-written prefs/data - never both for the same file.

- **Copy mode only**: run `mackup backup` / `mackup restore`. **Never run `mackup link`** - it replaces app files with symlinks and corrupts preferences on macOS 14+.
- **Whitelist only**: `mackup/config/mackup.cfg` (linked to `~/.config/mackup/mackup.cfg`) lists exactly which apps are backed up. A missing *or empty* `[applications_to_sync]` means "back up everything" - including ssh, git, zsh and vim - which fights the dotfiles symlinks and copies `~/.ssh` to cloud storage.
- **Storage is per machine, and nothing prompts for it**: the linked config resolves to `~/Mackup`, which is local-only until you point it at a synced folder - see [after a fresh install](#after-a-fresh-install) step 7 for the `ln -s` command. One committed config then serves every machine, and `dot-doctor` reports whether the resolved folder is synced. Mark the folder **"Available offline"** (Finder: *Keep Downloaded*) - cloud providers otherwise leave placeholders Mackup cannot restore from.
- **Never create a partial `~/.mackup.cfg`**: Mackup reads exactly one config file (`~/.mackup.cfg` → `$MACKUP_CONFIG` → `~/.config/mackup/mackup.cfg`) and does not merge them. A storage-only override silently drops the whitelist and `mackup backup` copies `~/.ssh` to the cloud. If you must override, repeat the whole file.
- **Custom apps**: add a `.cfg` under `mackup/config/applications/` in this repo; `script/bootstrap` links it to `~/.config/mackup/applications/` where Mackup picks it up. Paths are relative to `$HOME` (`[configuration_files]`) or to `~/.config` (`[xdg_configuration_files]`). Check `mackup show <app>` to see what will be backed up.
- **Raycast**: only the plist and plain config files are synced. Raycast's real data (snippets, quicklinks, hotkeys) lives in an encrypted local database that does not restore usefully - for a full backup use Raycast's own **Settings → Advanced → Export** (`.rayconfig` file).

## machine-local backup (optional, 1Password)

If the [1Password CLI](https://developer.1password.com/docs/cli/) (`op`) is installed, `1password/functions.zsh` adds two functions for the machine-local files from the table above (`~/.localrc`, the SSH overrides, the Atuin key, and the git identity files `~/.gitconfig.identities` + `~/.gitconfig-<label>`):

```sh
local-backup            # pack existing files into one tgz Document in 1Password
local-restore           # restore this machine's backup into $HOME
local-restore "dotfiles: other-machine"   # restore another machine's backup
```

- The Document is titled `dotfiles: <hostname>`; override with `DOTFILES_BACKUP_NAME`. A hostname rename after the backup (macOS appends `-2`-style suffixes and `macos/set-hostname.sh` strips them) orphans that Document, so restore it by the old title: `local-restore "dotfiles: <old-hostname>"`. The file list lives in `script/lib/machine-local.sh`, which `dot-doctor` reads too, so the two cannot drift. Deliberately **not** in the bundle: `~/.localgroups` (must exist before bootstrap, when `op` doesn't exist yet), `~/.gitconfig.local` (bootstrap regenerates it from the prompt) and the Mackup folder (app data, backed up by Mackup).
- `local-backup` builds the archive in a temporary file first and checks its gzip integrity and member list before uploading. A tar or archive check failure uploads nothing, so the previous Document stays intact.
- `local-restore` checks the archive before writing anything and only accepts the regular files listed in `script/lib/machine-local.sh` (option-like, unlisted, symlink or nested-path entries are refused). A missing file is restored (chmod 600); an existing file is kept when it is identical, or — for a `.pub` file — when it holds the same key. Any other existing file stops the restore before anything is written, naming the conflict. Existing unrelated `.pub` files are left alone. Without 1Password, back up those files yourself (password manager, encrypted archive, …); **secrets never go into Mackup** (see [app settings](#app-settings-mackup)).

## git identities

The primary identity is set during bootstrap; if you only ever commit as one identity, that's all you need. Folder-scoped identities are optional and managed with `bin/git-identity`:

```sh
bin/git-identity                 # show help
bin/git-identity add             # add an identity and choose its SSH key (interactive)
bin/git-identity list            # list folder rules, config files and SSH keys
bin/git-identity edit work       # change name, email or SSH key
bin/git-identity remove work     # remove the identity and all its folder rules
bin/git-identity assign work ~/Projects/Side/    # use it in another folder
bin/git-identity unassign ~/Projects/Side/       # detach that folder again
bin/git-identity default                         # choose the github.com key used elsewhere
bin/git-identity validate        # check files, folders, SSH keys and rule conflicts
```

Each identity lives in `~/.gitconfig-<label>`; its folder rules live in `~/.gitconfig.identities` as `[includeIf "gitdir/i:..."]` blocks. Git then applies the matching name/email and `core.sshCommand` automatically (`/i` means case-insensitive path matching). An SSH key belongs to an identity, not to a folder: `assign` reuses an identity (name, email and key) in another folder, and `edit` changes the key for all its folders. For a different key in one folder, create a second identity (the name and email may be the same). `unassign` keeps the identity; `list` shows it as `(no folder)`. Labels are restricted to letters, numbers, dots, underscores and hyphens.

The manager rejects duplicate folder assignments, warns before adding overlapping folder rules, and validates stale paths, malformed files or missing identity files. `list` shows each rule's name, email and current SSH key; `remove` previews every rule and file before deleting, then removes every rule that points to the selected identity as well as its config file — it never deletes SSH key files. New rules store paths under `$HOME` relative to `~` (and keep broader folders before narrower ones, so the more specific identity always wins); `validate` warns about older absolute paths.

When adding or editing an identity, the SSH picker lists keys discovered from the configured SSH agent and from `~/.ssh/*.pub`, grouped by fingerprint. The 1Password item name is shown first, with every matching local filename; a key shared by two identities only warns. Selecting a key that has no local file creates one from the agent's public key (named from the 1Password title, or a fingerprint fallback), never exporting a private key and never overwriting or deleting an existing file. Choosing a path accepts a valid `.pub` file; "no dedicated SSH key" removes `core.sshCommand`; "keep current" leaves an existing custom `core.sshCommand` untouched. Replacing a custom command requires explicit confirmation. `validate` reports missing/invalid key files and warns about shared keys. The identity files remain machine-local and are included in `local-backup`, so a reinstall gets them back.

## SSH keys

Private keys stay in 1Password; SSH and Git only need the public `.pub` files plus `core.sshCommand` (written by the identity picker as `ssh -o IdentitiesOnly=yes -i ~/.ssh/<key>.pub`). The configured agent is found through `ssh -G github.com`, so the shell's `SSH_AUTH_SOCK` does not have to point at 1Password.

- `bin/ssh-key-sync [--dry-run]` creates missing `~/.ssh/*.pub` files for every public key the agent offers. It reuses existing matching files, never overwrites or deletes, and fails safely if the agent is unavailable, empty, refusing or silent. It is optional: the `git-identity` picker creates the file for the key you select. Use it when something outside Git identities (for example `~/.ssh/config.local`) needs a public key file.
- `local-restore` restores archived `.ssh/*.pub` files without overwriting conflicts; existing files with the same key are kept.
- First cloning into an identity folder already uses that identity's key; a repository outside all identity folders uses the default key from `git identity default`. Without one, SSH tries the agent keys in order. The default is stored in `~/.ssh/config.default` (backed up) and applies only to the host `github.com`, so host aliases are unaffected. An identity's key is offered before it.
- If two identities share one key, a warning is shown but allowed. Rotating a key only changes the identity's `core.sshCommand`; the old `.pub` file is left in place until you delete it.

> **Note**: `user.name`/`user.email` scope *commit authorship*; `core.sshCommand` selects the SSH authentication key. They are independent fields stored in the same identity file.

## dot-doctor

`dot-doctor` is the health check - run it after a restore, after changing a group, or when something feels off. It reports missing or wrong symlinks (same rules as `script/bootstrap`), broken `~/.config` links, the Mackup whitelist and storage, `~/.localgroups` provenance and unknown groups, machine-local files, git identities (including plain `gitdir:` rules and missing identity folders), the screen-lock setting, tools and mise, and exits non-zero only on real failures.

It never changes anything. A `[WARN]` is something to read; a `[FAIL]` is something to fix.

## moving to a new Mac

The order matters, because three things cannot be recreated from the repo: the 1Password bundle, app-written settings (Mackup) and anything you forgot to push.

**On the old machine:**

1. `dot-doctor` - fix what it fails first, so you migrate a known-good state
2. `local-backup` - packs the files listed under [machine-local backup](#machine-local-backup-optional-1password) into one Document titled `dotfiles: <hostname>`; then `mackup backup` for app settings and data
3. Push every branch you care about (including work-in-progress) and note unpushed stashes

**On the new machine:** Follow [after a fresh install](#after-a-fresh-install) in order; the restore, SSH key sync, Mackup link and Mackup restore steps each fail quietly if the earlier one isn't done (no group apps / no restore / local-only Mackup / partial restore).

## removing

`script/uninstall` deletes every symlink in `$HOME` and `~/.config` that points into this repo, and stops there - Homebrew packages, `~/.gitconfig.local` and app data are left untouched. Remove the repo clone afterwards for a clean slate.

## credits

The structure, the `topic/` layout, the `.symlink` and `bin/` conventions and the auto-loading `.zsh` files come from [Zach Holman's dotfiles](https://github.com/holman/dotfiles). `LICENSE.md` is his MIT licence, unchanged; this fork adds the app groups, the macOS/Mackup/1Password integration and the doctor. Mackup's config format was shaped by [Dries Vints' dotfiles](https://github.com/driesvints/dotfiles) and the [dotfiles.github.io](https://dotfiles.github.io/) community.
