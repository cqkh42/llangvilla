# Design

What the machine is meant to be, and the choices about its look. Brought into the repo from the original target design (November 2026), keeping only what still holds; how each part works is in the part READMEs, and why things are done this way is in [decisions](decisions.md).

## The end state

An OptiPlex that installs itself from a USB stick and boots to a Mac-like KDE Plasma desktop. Every setting and dotfile comes from this repo, and one command, `sudo /opt/llangvilla/config/apply.sh`, re-applies it.

| Layer | Owns | Where |
|---|---|---|
| Base (installer) | Arch Linux, systemd-boot, btrfs, KDE Plasma on Wayland, Plasma Login Manager | [`installer/`](../installer/README.md) |
| System (Ansible) | Apps, the system-wide Colloid theme, fonts, the login screen's look, the avatar, Nix, cleanup timers | [`config/ansible`](../config/README.md) |
| User (home-manager + plasma-manager) | The Mac-like layout, theme selection, shortcuts, dotfiles; pinned by `flake.lock` | [`config/home`](../config/README.md#user-layer) |

The VM test is the proof: it installs, applies the config twice (the second run must change nothing), logs in and checks what you would see ([vm](../vm/README.md)).

## The look

The Mac feel comes mostly from the layout, which plasma-manager sets in `config/home/modules/plasma.nix`. Colloid dark supplies the rounded shapes and colours, and Inter is the interface font. The names live in `config/home/theme.json`, shared by the desktop and the login screen.

```
┌──────────────────────────────────────────────────────────────┐
│ Arch launcher                     tray  weather  clock       │  top bar, 28 px, translucent
│                                                              │
│   ● ● ●  window title         (buttons on the left)          │
│                                                              │
│                                                              │
│                 ┌──────────────────────────┐                 │
│                 │  dock: files, Firefox,   │                 │  floating, centred,
│                 │  Konsole, Kate, Settings │                 │  moves out of the way
│                 └──────────────────────────┘                 │
└──────────────────────────────────────────────────────────────┘
```

| Part | Uses | Installed by | Selected by |
|---|---|---|---|
| Global Theme | "Colloid Dark", ours: the parts below with Breeze widgets; current, and the default for light and dark | `theme` (Ansible) | `plasma.nix` |
| Plasma style and window decorations | Colloid dark | `theme` | `plasma.nix` |
| Colour scheme | Colloid's own dark scheme, blue accent | `theme` | `plasma.nix`; the login screen by `login_screen` |
| Qt widgets | Breeze, coloured by the scheme (not Kvantum) | the base | `plasma.nix` |
| GTK 3 and 4 | Colloid-gtk, dark | `theme` | `gtk.nix` |
| Firefox | Colloid-gtk's Firefox theme, dark, tabs in the title bar | `theme` | `firefox.nix` |
| Icons | Papirus-Dark (flat, made for dark backgrounds; Colloid's app icons sit on white tiles) | `theme` | `plasma.nix`, `gtk.nix`; the login screen by `login_screen` |
| Cursor | Phinger light (white), 24 px, one theme everywhere | `theme` | `plasma.nix`, `gtk.nix`; the login screen by `login_screen` |
| Fonts | Inter (interface), JetBrains Mono Nerd Font (monospace) | `packages` | `plasma.nix`, `gtk.nix` |
| Top bar | See-through over a blur, an accent tint behind an icon on hover: Panel Colorizer | `plasma_widgets` | `plasma.nix` |
| Tray icons | Papirus's, not the Plasma style's (Colloid's thin line icons are left out) | `theme` | `theme` (`install-plasma-style.py`) |
| Wallpaper | A lofi seafront at dusk (pier, moored boats, a cat), drawn as an SVG (`config/assets/seafront.svg`) and rendered at 3840×2160 | `login_screen` | `plasma.nix`: desktop and lock screen; `login_screen`: login screen |

- **Window buttons** on the left. Colloid's decorations already draw them as red, yellow and green circles, so no recolouring.
- **KRunner** on Meta+Space acts as a Spotlight-style launcher.
- **Top bar**: the tray shows notifications, media and volume; network (wired, so nothing to watch), clipboard, devices, Bluetooth, keyboard layout and peripheral batteries are behind its arrow. Beside it, the weather for the place in `host.json` (BBC Weather) with the temperature, then the clock (the time only), whose calendar shows the date, English bank holidays, moon phases, seasons and week numbers.
- **Effects**: the magic lamp (genie) when minimising; blur behind translucent windows and panels.
- **Login screen**: Plasma Login Manager, one user, no autologin: it opens on that user with the password field ready.
- **Login splash**: none; Plasma goes straight from the password to the desktop (`plasma.nix`).
- **Boot**: systemd-boot, no boot theme for now.

## Menus: no menu bars

Of the options considered (a global menu in the top bar; menu bars as they are; app menus only where an app has none of its own; no menu bars at all), the choice was **no menu bars**: KDE apps get their menu bar switched off in each app's config and use their ☰ button, and the top bar shows no menus. `Ctrl+M` brings an app's menu bar back. Set in `config/home/modules/apps.nix`; every new GUI app gets its ☰ or compact-menu setting turned on where it has one.

## Terminal: Konsole, zsh and Starship

Konsole stays the terminal: Dolphin's and Kate's terminal panels are Konsole too, so one profile styles all three, and it takes the Colloid decoration, the ☰ menu and Plasma's blur like any other window.

- **Colours**: a Konsole scheme, `ColloidDark`, built from Colloid's own palette (Colloid ships no Konsole scheme): each hue's dark shade is the normal ANSI colour and its light shade the bright one, on the window grey `#2c2c2c`. Starship, fzf and `ls` use the ANSI names, so the scheme is their one palette.
- **Konsole profile**: about 85 % opaque with blur, 12 px padding, a thin blinking I-beam in the accent blue, the tab bar only with two or more tabs, unlimited scrollback, the monospace font from `theme.json`, the current folder as the tab title.
- **Shell**: zsh (from pacman, the login shell) with home-manager's own completion, autosuggestions, syntax highlighting and history-substring-search; no framework. Emacs keys, plus the ones zsh leaves unbound (Ctrl+arrows, Home, End, Delete, Ctrl+Backspace). History: 50,000 lines shared live between tabs, in `~/.local/state/zsh`; the config is in `~/.config/zsh`. bash stays configured as a fallback, and root keeps bash.
- **Prompt**: Starship on two lines: powerline blocks for the folder, git, the Nix shell, the duration (over 2 s) and the exit code (each only when it applies), then `❯`, red after a failure. No clock: the top bar has one.
- **Tools**: fzf (Ctrl+R, Ctrl+T, Alt+C, fed by fd), eza for `ls` (icons, git status), bat (also for man pages), fd, ripgrep, zoxide (`z`, `zi`), and delta for git's diffs; all use the ANSI colours. fastfetch shows the Arch logo and the machine's details in each new Konsole window or tab (not in Dolphin's or Kate's panels, nested shells or SSH). `EDITOR` is vim until the editor is chosen. No tmux.

Set in `config/home/modules/shell.nix` and `terminal.nix`; the login shell by the `login_shell` role.

## Still open

- The editor, and which configs to edit in place rather than re-apply ([#15](https://github.com/cqkh42/llangvilla/issues/15)).
- Boot menu hidden or visible.
- Deferred: Catppuccin colours, Kvantum, another terminal, Flatpak, a Plymouth splash ([#16](https://github.com/cqkh42/llangvilla/issues/16)); light mode via Plasma's light/dark switching; a second machine with its own `host.json`.
