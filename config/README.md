# config

Personalises an installed machine. `apply.sh` runs the Ansible playbook, which owns the system; near the end it runs home-manager, which owns the user's home; its last role makes zsh the login shell. First boot runs it once; after that, run it by hand.

## Usage

```
sudo /opt/llangvilla/config/apply.sh [--no-pull] [-- ANSIBLE-PLAYBOOK-ARGS...]
```

It pulls (unless `--no-pull`) and re-runs the new `apply.sh`, takes a [snapshot](#snapshots), upgrades the whole system with `pacman -Syu` (installing against a stale database is a partial upgrade on Arch), then runs `ansible/site.yml`. Arguments after `--` go to `ansible-playbook`, e.g. `-- --tags theme` (each role is tagged with its name) or `-- -v`. It never reboots: it says when the kernel was upgraded. At first boot its output is in `journalctl -u llangvilla-firstboot.service`.

A machine installed without the hook: `git clone https://github.com/cqkh42/llangvilla.git /opt/llangvilla` as root, then run it.

## Layout

```
config/
├── apply.sh
├── assets/            wallpaper and avatar
├── home/              the user layer: a home-manager flake
│   ├── theme.json     the look (read by Nix and Ansible)
│   ├── host.json      the machine: user, keyboard, mirror countries, weather place
│   └── modules/       plasma, gtk, firefox, apps, git, gh, shell, terminal
└── ansible/
    ├── site.yml       checks the user exists, then runs the roles in order
    └── roles/         packages, mirrors, boot, firewall, theme, login_screen,
                       user_avatar, nix, housekeeping, home_manager, login_shell
```

Each role's defaults and comments say what it does.

## User layer

`config/home` is applied as the user with `home-manager switch -b backup`, from a `path:` flake reference (the checkout is root's, and the VM copies it without `.git`).

- **What goes where:** GUI apps, themes, fonts and anything Plasma or Qt loads come from pacman (Ansible): Nix GUI apps need nixGL on Arch, Nix Qt plugins can't load into Arch's Qt, and the login screen can't see the Nix profile. Dotfiles, settings and command-line tools come from Nix.
- **Pinned** by `flake.lock`; Dependabot bumps it weekly.
- **Edit dotfiles in the repo, not on the machine:** a clashing file is moved to `*.backup`, and a second clash replaces that backup.
- **Plasma in two steps:** plasma-manager writes settings files during the switch; colours, icons, cursor, wallpaper and panels are applied at the next login. `overrideConfig` is on, so the repo wins over System Settings.
- To add a module, put it in `modules/`, import it from `home.nix`, `make fmt-nix`.

## Snapshots

Before every upgrade `apply.sh` takes a read-only snapshot of `/` as `/.snapshots/before-upgrade-<time>` and keeps the newest 3, so roll back soon after a bad upgrade. Not covered: `/home`, `/var/log`, the package cache and `/boot`.

One file or package: copy it from the snapshot, or `sudo pacman -U /var/cache/pacman/pkg/<name>-<old version>-*.pkg.tar.zst`.

The whole system, from the running machine or the live stick:

```bash
sudo mount -o subvolid=5 "$(findmnt -nvo SOURCE /)" /mnt
sudo mv /mnt/@ /mnt/@broken
sudo btrfs subvolume snapshot /mnt/@.snapshots/before-upgrade-<…> /mnt/@
sudo umount /mnt && sudo reboot
```

The boot entry names `subvol=@`, so the new `@` is used (`snapper rollback` would do nothing here). `/boot` still has the newer kernel, so then `sudo pacman -S linux linux-lts` and reboot again. Once all works, delete `@broken` the same way.

## Writing tasks

The first run is before the login screen, and every run is as root. Tasks must:

- **Never restart `plasmalogin`/`display-manager`**, handlers included: first boot would hang for good. Write the config file; it's read on start.
- **Never reboot.** The hook reboots once after success.
- **Not need a desktop session:** no dconf, user units, `loginctl` or `kwriteconfig6` against a session.
- **Be idempotent:** the VM test fails if the second run reports a change.
- **Put user settings in `config/home`**, not Ansible.
- **Open a port in the role that adds the service** (`community.general.ufw`); everything else incoming is blocked.
- **Use `community.general.pacman` without `update_cache`**: `apply.sh` has upgraded already. No AUR without a helper run as the user.
- Check mode isn't supported: try a change in the VM.

## Removing things

Ansible only manages what it mentions: taking a package, file or role out leaves it on the machine. Move a package to `packages_remove`, apply, then empty the list. For anything else, add a `state: absent` task, apply, then delete it. The `theme` role clears old upstream files itself when a pin changes.

## Making a change

1. Edit or add a role (list it in `site.yml`), or a module in `home/`.
2. `make lint`.
3. `make vm-config` on an existing test VM, then `vm/test-vm.sh boot` to look.
4. PR into `develop`; the full VM test runs on the release to `main`.
5. After the release, `sudo /opt/llangvilla/config/apply.sh`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `System upgrade failed` | Fix it with pacman (often an [Arch news](https://archlinux.org/news/) step), re-run |
| `git pull failed` | `git -C /opt/llangvilla status`, or apply as is with `--no-pull` |
| `Apply the user layer` fails | Read home-manager's error; move a file it won't replace aside |
| `Another apply.sh is already running` | Wait, or `pgrep -af apply.sh` |
| SSH times out after many quick connections | The firewall's rate limit (6 in 30 s): wait, or reuse connections |
| A run hangs | A task restarts the display manager or waits for a session |
