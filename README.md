# dotfiles

Fedora workstation setup: the [mango](https://github.com/DreamMaoMao/mangowc) Wayland compositor, a [Quickshell](https://quickshell.org) bar, launcher, notification daemon and lock screen, zsh, kitty and Neovim. A single [`mise bootstrap`](https://mise.jdx.dev/bootstrap.html) config installs the packages, enables services and links the configs into place.

## New machine

On a fresh Fedora install, as your normal user (not root):

```sh
git clone https://github.com/aten2005/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh                     # add -E nvidia --save-env on machines with an NVIDIA GPU
```

`install.sh` covers what `mise bootstrap` can't do on a bare system:

1. Installs mise from the Terra repo.
2. Links `~/.config/mise` to `~/dotfiles/mise`. Anything already there is moved to `~/.config/mise.bak.<timestamp>`.
3. Runs `mise bootstrap`, passing along any flags you gave it.

It asks before each step that needs sudo. Log out and back in afterwards so the new login shell and group memberships apply, then pick **mango** at the login screen.

On NVIDIA machines, wait until `modinfo -F version nvidia` prints a version before rebooting, because the kernel module builds in the background.

## Everyday use

After the first run you only need mise:

| Command | What it does |
|---|---|
| `mise bootstrap plan` | Show what would change, without changing anything |
| `mise bootstrap` | Apply the config: install missing packages and fix any links that drifted |
| `mise bootstrap status` | Current state of every part of the config |
| `mise bootstrap --only packages` | Run a single part (others: `files`, `services`, `repos`, `dotfiles`, `tools`) |
| `mise dot status` | Check that every dotfile is linked correctly |

Running `mise bootstrap` again is safe. Anything already in place is left alone, and every hook checks before it acts.

### Editing configs

The configs are **symlinks** into this repo, so an edit in `~/.config/...` is an edit to the repo and shows up in `git status`. Commit and push as usual. Nothing syncs on its own.

| Live path | Repo path |
|---|---|
| `~/.zshrc`, `~/.p10k.zsh` | `.zshrc`, `.p10k.zsh` |
| `~/.config/mango` | `mango/` |
| `~/.config/quickshell` | `quickshell/` (hot-reloads on save) |
| `~/.config/kitty` | `kitty/` |
| `~/.config/nvim` | `nvim/` (LazyVim) |
| `~/.config/kanshi` | `kanshi/` |
| `~/.claude/settings.json`, `~/.claude/CLAUDE.md` | `claude/` (Claude Code settings and global instructions) |
| `~/.local/share/wallpapers` | `wallpapers/` |
| `~/.local/share/fonts/*` | `fonts/*` (one link per font file) |

To track a new config:

1. Move it into the repo.
2. Add a line under `[dotfiles]` in `mise/config.toml`.
3. Run `mise bootstrap --only dotfiles`.

A new font works the same way: drop it into `fonts/`, then run `mise bootstrap --only dotfiles`. The font cache refreshes automatically afterwards.

If a tool replaces a link with a plain file (`p10k configure` can do this), `mise dot status` reports it. Copy the changes back into the repo, delete the plain file, and run `mise bootstrap --only dotfiles`.

### Adding packages

Add an entry to `[bootstrap.packages]` in `mise/config.toml`, then run `mise bootstrap`:

```toml
"dnf:htop" = "latest"
"flatpak:org.gimp.GIMP" = "latest"
"dnf:some-driver" = { version = "latest", env = "nvidia" }   # only with -E nvidia
```

Removing an entry does **not** uninstall the package. Run `sudo dnf remove <name>` yourself.

### Runtimes

`[tools]` in `mise/config.toml` sets the global versions of node, bun, pnpm and uv. Projects can pin their own versions with `mise use` or a `.nvmrc` / `.python-version` file. The shell picks them up via `mise activate` in `.zshrc`.

## What the config sets up

The full list is in [`mise/config.toml`](mise/config.toml). In order:

- **Repos:** RPM Fusion (free and nonfree), Terra, Flathub, VS Code and Google Chrome.
- **Codecs:** swaps Fedora's `ffmpeg-free` for the full ffmpeg, and adds the freeworld GStreamer and libav packages.
- **Packages:** CLI tools, compilers (gcc, Rust, Go, Java), Docker, the mango and quickshell desktop stack, and apps (Chrome, VS Code, LibreOffice, mpv and others). Spotify comes from Flathub, and ytm-rs from its release RPM.
- **System files:** the root helper and polkit rule behind the bar's WireGuard dropdown (see [WireGuard tunnels](#wireguard-tunnels)).
- **Services:** docker, tuned and tuned-ppd, bluetooth and sshd, all enabled and started.
- **User:** zsh as the login shell, and membership in the `docker` and `dialout` groups.
- **Shell:** oh-my-zsh, powerlevel10k and zsh-autosuggestions, cloned into `~/.oh-my-zsh`.
- **Dotfiles:** the links listed above.
- **Runtimes:** node 22, bun, pnpm and uv.

## Desktop keybinds

| Keys | Action |
|---|---|
| `Alt+Space` | Search everything |
| `Alt+R` | App launcher |
| `Alt+Shift+V` | Clipboard history |
| `Alt+Shift+E` | File search |
| `Super+.` | Emoji picker |
| `Super+Return` | Terminal (kitty) |
| `Alt+S` / `Alt+N` / `Alt+M` / `Alt+B` | Drop-down terminal / OpenTodo / YouTube Music (ytm-rs) / Karakeep |
| `Super+Q` | Close window |
| `Super+Shift+L` | Lock screen |
| `Super+Shift+P` | Screenshot a region to the clipboard |
| `Super+Tab` | Workspace overview |
| `Alt+Tab` / `Alt+Shift+Tab` | Cycle windows |
| `Super+1…9` / `Super+Shift+1…9` | Go to / move window to a tag |
| `Super+Arrows` / `Super+Shift+Arrows` | Focus / move window |
| `Super+F` / `Super+A` | Fullscreen / maximize |
| `Super+N` | Switch layout |
| `Super+C` / `Super+Shift+C` | Hide notification popups / dismiss all notifications |
| `Super+Shift+N` | Toggle do not disturb |
| `Play` / `Next` / `Prev` media keys | Control the player shown in the bar |
| `Super+Shift+R` | Reload mango config |

The rest are in [`mango/config.conf`](mango/config.conf).

### Locking and idle

Quickshell does what swaylock and swayidle used to (`quickshell/modules/LockScreen.qml` and `Idle.qml`):

- Locks before suspend and on `loginctl lock-session`.
- Never locks or turns the screens off on its own. The timeouts at the top of `Idle.qml` turn that on (seconds; `0` means never): `lockTimeout`, `screenOffTimeout`, and `lockedScreenOffTimeout` for the lock screen.
- With timeouts set, apps holding an idle inhibitor (video players, fullscreen browsers) keep the screen awake, and `qs ipc call idle toggleInhibit` does the same until you run it again.

The password check uses the same PAM stack as `login`. If quickshell crashes while locked, mango keeps the session locked on a blank screen. To recover, switch to a TTY and run `WAYLAND_DISPLAY=wayland-0 quickshell -d`, then `qs ipc call lock lock` to put a new lock screen up, which you can unlock.

### WireGuard tunnels

The shield in the bar lists the tunnels in `/etc/wireguard`. Each one has a switch to turn it on or off (through its `wg-quick@<name>` service) and a pencil to edit its config. The **+** button adds a new tunnel with a fresh private key.

Reading `/etc/wireguard` needs root, so the dropdown goes through a small helper run with `pkexec`. `mise bootstrap --only files` installs it, copied rather than linked, so nothing running as you can change what runs as root:

| Installed at | Repo path |
|---|---|
| `/usr/local/libexec/quickshell-wg` | `quickshell/system/quickshell-wg` |
| `/etc/polkit-1/rules.d/50-quickshell-wg.rules` | `quickshell/system/50-quickshell-wg.rules` |

Listing tunnels and turning them on or off needs no password. Opening, saving or deleting a config asks for one, since the config holds the private key, and won't ask again for a few minutes. After editing either file in the repo, run `mise bootstrap --only files` again to install the new copy.

## Testing the setup

The Dockerfile runs `install.sh` in a clean Fedora 45 container, which checks the config without touching this machine:

```sh
docker build -t dotfiles-test .
docker run --rm -it --network host dotfiles-test
```

`--network host` is needed for the git clones. Services and the login shell won't fully apply inside a container. To check this machine against the config instead, run `mise bootstrap plan`.

## Not in use

These are old configs kept for reference. The bootstrap doesn't link them:

- `alacritty/`
- `hyprland.conf`
- `mangobar/`
- `waybar/`
- `.wezterm.lua`
