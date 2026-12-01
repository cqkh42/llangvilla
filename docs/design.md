# Design

What the machine should be. An OptiPlex that installs itself from a USB stick and boots to a Mac-like KDE Plasma desktop, with every setting and dotfile from this repo, re-applied by `sudo /opt/llangvilla/config/apply.sh`.

| Layer | Owns |
|---|---|
| Base (installer) | Arch, systemd-boot, btrfs, Plasma on Wayland, Plasma Login Manager |
| System (Ansible) | Apps, the system-wide theme, fonts, the login screen, the avatar, Nix, cleanup timers |
| User (home-manager, plasma-manager) | The layout, theme selection, shortcuts, dotfiles, the shell |

## The look

The Mac feel is the layout (`config/home/modules/plasma.nix`); Colloid dark gives the shapes and colours. The names are in `config/home/theme.json`, shared by the desktop and the login screen.

```
┌──────────────────────────────────────────────────────────────┐
│ Arch launcher                     tray  weather  clock       │  top bar, translucent
│   ● ● ●  window title         (buttons on the left)          │
│                 ┌──────────────────────────┐                 │
│                 │  dock: files, Firefox,   │                 │  floating, centred,
│                 │  Konsole, Kate, Settings │                 │  moves out of the way
│                 └──────────────────────────┘                 │
└──────────────────────────────────────────────────────────────┘
```

| Part | Uses |
|---|---|
| Global Theme | Our "Colloid Dark": Colloid's parts with Breeze widgets (not Kvantum) |
| Plasma style, decorations, colours | Colloid dark, blue accent |
| GTK 3/4, Firefox | Colloid-gtk dark; Firefox with tabs in the title bar |
| Icons | Papirus-Dark, in the tray too |
| Cursor | Phinger light, 24 px |
| Fonts | Inter; JetBrains Mono Nerd Font |
| Wallpaper | A lofi seafront at dusk (`config/assets/seafront.svg`), on desktop, lock and login screens |
| Terminal | Konsole with a Colloid palette, zsh, Starship; no tmux |

- No menu bars: KDE apps use their ☰ button; `Ctrl+M` brings one back.
- KRunner on Meta+Space; the magic lamp when minimising; no login splash.
- Login screen: one user, no autologin.
