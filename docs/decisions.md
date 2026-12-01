# Decisions

What was decided about how this repo works, and why. Newest last. When a decision changes, add an entry that says which one it replaces; don't rewrite history. The details live in the linked PRs and issues; the docs say how things work today.

Entries 1–19 come from the holistic review of November 2026; 20–26 from its follow-up.

## 1. One repository, three parts

**Decision:** keep the installer, the config and the VM test in one repo, as three separate parts. The only link between installer and config is the first-boot hook (a repo URL and an entrypoint path).

**Why:** one owner, one machine, one VM test that covers both parts. A split would mean pull requests across two repos and a VM test that fetches both, for no gain. The hook is already the seam, so a split later costs one `CONFIG_REPO_URL` change.

**Would change if:** the config needs to be private, the installer gets other users, or a second kind of machine arrives with a different lifecycle (see 2).

## 2. The repo stays public

**Decision:** public. The full name and avatar stay in the repo, by choice. Nothing secret or private goes in: dotfiles use GitHub's noreply address, and tokens or private settings stay in untracked files that the managed config includes (#15).

**Why:** first boot clones over HTTPS without credentials. A private repo would need a deploy key on the stick, a credential in the most fragile step.

## 3. Ansible for the system, Nix home-manager for the user

**Decision:** Ansible owns everything outside `$HOME` and runs as root. Its last role applies a home-manager flake (`config/home`) as the user. GUI apps, themes and anything Plasma or Qt loads come from pacman; dotfiles, settings and command-line tools come from Nix. Kept by 44.

**Why:** declarative, pinned user settings that can roll back. Nix GUI apps need nixGL on Arch, Nix Qt plugins can't load into Arch's Qt, and system users (the login screen) can't see the Nix profile.

## 4. The base holds only what boots to a usable desktop

*Amended by 43:* Discover is back, without PackageKit, for firmware updates.

**Decision:** `installer/packages.txt` is Plasma, the login manager, drivers, audio, Bluetooth, networking, and `nano` as a rescue editor. Everything else, including build tools, man pages, reflector and the firewall's settings page, is in the config. Discover, `print-manager` and `plasma-vault` were dropped (#25).

**Why:** the config applies to the running machine; the base only changes on a reinstall. Discover did almost nothing on Arch without PackageKit, and would be a second upgrade path with it.

## 5. Every apply upgrades the whole system, and only reports what needs a restart

*Amended by 46:* only a kernel upgrade is reported.

**Decision:** `apply.sh` runs `pacman -Syu` first, every time. Afterwards it reports a needed reboot (kernel upgraded), re-login (a session on replaced libraries) or service restarts. It never reboots or restarts anything itself (#17).

**Why:** on Arch, installing against a stale package database is a partial upgrade. Rebooting or restarting unasked would break first boot, which runs before the login screen.

## 6. First boot: everything before the login screen, no time limit

*Amended by 46:* the log is the unit's journal, not `/var/log/llangvilla/`. *Amended by 48:* no failure notice.

**Decision:** the whole config runs at first boot, before the login screen, with no time limit. The clone retries for about 5 minutes; a failure leaves a notice on the console and in SSH logins; every run is logged in `/var/log/llangvilla/`; a stale pacman lock is removed when no pacman runs (#17).

**Why:** killing the run mid `pacman -Syu`, as the old 30-minute limit could, may break the system. The machine isn't in use yet, and SSH and `Ctrl+Alt+F2` work meanwhile.

## 7. zswap off

**Decision:** `zswap.enabled=0` on the kernel command line, from the installer for new installs and the `boot` role for existing ones (#17).

**Why:** swap is zram; zswap in front of it only adds overhead (Arch wiki).

## 8. One file for the look

**Decision:** theme names, cursor, fonts and wallpaper live in `config/home/theme.json`, read by Nix and by the `login_screen` role (#17).

**Why:** they were spelled out in three places that had to agree. The file is in `config/home` because the flake can only read files inside its own directory.

## 9. home-manager overwrites its backups; the GTK files are forced

**Decision:** a second clash on a file replaces its `.backup` instead of failing the switch. The three GTK settings files are overwritten on every apply, without a backup (#23).

**Why:** with plain `-b backup`, a second clash fails the whole apply. The VM test saw Plasma replace `~/.gtkrc-2.0` at login. Rule: edit dotfiles in the repo, not on the machine.

## 10. A snapshot before every upgrade, the newest 3 kept; no snapper

**Decision:** `apply.sh` takes a read-only btrfs snapshot of `/` before each upgrade and keeps the newest 3. snapper and snap-pac are gone (#23).

**Why:** the config is idempotent but doesn't pin package versions, so a bad Arch upgrade comes back on every re-apply and reinstall; a snapshot is the undo. One snapshot would be replaced by the next run after a bad upgrade, so 3. snapper was installed but never configured, and its `snapper rollback` doesn't work with a layout whose boot entry names `subvol=@`.

## 11. A firewall: ufw

**Decision:** incoming traffic blocked, outgoing allowed, SSH allowed and rate-limited. A role that adds a listening service opens its own port (#24).

**Why:** cheap defence in depth: a new listening service has to be a decision. ufw is simple and backs Plasma's firewall settings page; firewalld's zones matter for laptops, not a desktop that doesn't move.

## 12. Weekly housekeeping

*Amended by 43:* the firmware check is gone, and home-manager prunes its generations and the Nix store.

**Decision:** weekly timers keep the last 3 versions of each package, delete home-manager generations older than 30 days and collect Nix garbage, and check for firmware updates. The firmware check only notifies, through the login message; installing stays manual (#30).

**Why:** the package cache and the Nix store only grow otherwise. BIOS updates need a reboot, so they're a deliberate act.

## 13. The VM test runs the real first boot on the working tree

**Decision:** the test serves a snapshot of the working tree to the VM, whose first boot runs the real hook on it. The config phase then checks what the config produced, logs in through a test-only autologin, and re-applies (#26). Narrowed by 42: results are checked only where a bug once failed silently.

**Why:** the hand-over is the most fragile path, and it used to be tested only against `main`. The result checks catch changes that "succeed" without landing. On its first run this found a real bug: the login screen's colour scheme was rewritten on every apply after a reboot.

## 14. Every SSH command in the VM test has a time limit

**Decision:** 5 minutes by default, longer per step (applies 40). The job limit is a backstop at 75 minutes (#35).

**Why:** a hung command stalled a run for 41 minutes with its log hidden, and could have gone on to 150.

## 15. Dependency bumps: Dependabot wherever it can, an upstream check for the rest

**Decision:** Dependabot bumps GitHub Actions, the pinned linters and `flake.lock` weekly. Actions and linter bumps merge themselves once lint passes; Nix bumps get the VM test started and are merged by a person. A weekly upstream check opens issues for Colloid and Ventoy (#31). Since 36 all three merge themselves into `develop`.

**Why:** as little hand-work as possible, with a person's review where a bump changes what the machine runs. Colloid could go to Dependabot only as git submodules, which track branch heads rather than release tags and change how first boot fetches the repo.

## 16. One copy of every check: the Makefile

**Decision:** the checks are `make` targets, which CI and the docs both use. A link check covers the docs' relative links and anchors.

**Why:** the lint commands were written out in four places.

## 17. Backups: parked

**Decision:** backups of `/home` are needed but not designed yet (#20: destination and tool open).

**Why:** the design is "wipe and rebuild from the repo", and `/home` isn't in the repo, so today a reinstall loses it.

## 18. mDNS: backlog

**Decision:** not now (#29). First check whether the router already gives the machine a name.

## 19. Open: upgrading Ventoy on an existing stick

**Moot since 41:** there is no Ventoy.

**Not decided yet.** Today `build-usb.sh` keeps whatever Ventoy a stick already has, so a newer pinned Ventoy only reaches new sticks, or ones rebuilt with `--force` (which wipes them). Ventoy's own non-destructive update (`Ventoy2Disk.sh -u`) could become an `--update-ventoy` option.

## 20. The VM test runs on pull requests

**Decision:** `vm-test.yml` runs on every PR that touches `installer/`, `config/` or `vm/`, Dependabot's Nix bumps included, as well as weekly and on demand ([#38](https://github.com/cqkh42/llangvilla/issues/38)). Replaces the "start it on the branch" step of 15 for Nix bumps. Replaced by 36: it runs on releases.

**Why:** lint was the only automatic check, and every VM run had been started by hand. Twenty minutes on a free runner is cheap next to a broken first boot.

## 21. One installer path: btrfs, first boot before the login screen

**Decision:** `ROOT_FS=ext4` and `FIRSTBOOT_BEFORE_LOGIN=0` are gone ([#44](https://github.com/cqkh42/llangvilla/issues/44)).

**Why:** neither was ever tested. Snapshots before upgrades (10) need btrfs, and a background first boot combined with its reboot could restart the machine mid-session. One tested path beats two untested options.

## 22. One file for the machine's facts

**Decision:** the login user, keyboard layout and mirror countries live in `config/home/host.json`, read by Nix and Ansible, beside `theme.json` (8). `host_vars` is gone ([#40](https://github.com/cqkh42/llangvilla/issues/40)). The installer's `autoinstall.env` keeps its own copy (1).

**Why:** the user name alone was in five places that had to agree.

## 23. Removing things is explicit

**Decision:** `packages_remove` for packages; a `state: absent` task, kept until the machine has applied it, for a role's files. The theme role clears old files when a pin changes. App-like packages moved from the base to the config, where they can be removed ([#43](https://github.com/cqkh42/llangvilla/issues/43)). The VM test of `packages_remove` and the retired Colloid tasks were dropped before the first install ([#84](https://github.com/cqkh42/llangvilla/issues/84)).

**Why:** Ansible only converges on what it mentions; a package taken out of a list stayed installed for good, and anything in the base stayed until a reinstall.

## 24. Notices: in the login message and on the desktop

*Replaced by 43.*

**Decision:** checks that find something write `/etc/motd.d/llangvilla-*`; an autostart entry from home-manager shows each one as a notification at desktop login. New checks: disk health weekly (SMART, btrfs errors, the monthly scrub) and an apply reminder after 14 days. `apply.sh` prints the Arch news since the last upgrade before upgrading ([#41](https://github.com/cqkh42/llangvilla/issues/41), [#42](https://github.com/cqkh42/llangvilla/issues/42)).

**Why:** the login message only shows over SSH and on the console, so on a desktop the firmware notice went unseen. With no backups yet (17), a failing disk needs saying early; and upgrades happen only when `apply.sh` is run, so it needs a nudge and the news that may need a manual step.

## 25. Docs: one home per fact; open questions are issues

**Decision:** each fact is described in one place and linked from the others; `CLAUDE.md` holds only what an agent needs beyond the READMEs; the design lives in `docs/design.md`, not on claude.ai. This log holds decisions only: open questions and parked work are issues. Entries 17–19 are tracked as [#20](https://github.com/cqkh42/llangvilla/issues/20), [#29](https://github.com/cqkh42/llangvilla/issues/29) and [#46](https://github.com/cqkh42/llangvilla/issues/46) ([#45](https://github.com/cqkh42/llangvilla/issues/45)).

**Why:** the role list, the `make` targets and the first-boot hook were each written out in three or four places that drifted; the design doc was outside the repo, so code comments pointed at nothing a reader could open.

## 26. A dry run is an apply.sh option

**Decision:** `apply.sh --dry-run` runs the playbook in check mode with `--diff`, with no upgrade and no snapshot; the user layer is built, not switched to. It replaces `--no-upgrade -- --check --diff`, and `apply.sh` no longer looks inside ansible's arguments. The VM test runs it after a clean apply and expects no changes.

**Why:** spotting a dry run by matching `--check` in the arguments missed combined flags like `-CD`, and a dry run that skipped the user layer said nothing about it. One option is easier to remember than three flags.

*Replaced by 40.*

## 27. A `qdbus` for plasma-manager

**Decision:** the `home_manager` role installs `qt6-tools` and links `/usr/local/bin/qdbus` to Qt 6's `qdbus`. The VM test checks that plasma-manager's panel and wallpaper scripts succeeded at login.

**Why:** plasma-manager is written for NixOS, where `qdbus` is on the PATH; on Arch it is `qdbus6`. Its desktop scripts (panels, wallpaper) failed at every login without a trace, so the first look at the VM showed Plasma's default panel and wallpaper, while the settings written to files (colours, fonts, buttons) were in place and the test passed. A link is smaller than pulling Nix's Qt tools into the user layer, and system-wide it is on the session's PATH however Plasma starts.

## 28. A Global Theme of our own; Colloid's Plasma style patched

**Decision:** the `theme` role writes a Global Theme, `org.llangvilla.colloid-dark` (id in `theme.json`): the Colloid parts with Breeze widgets, defaults and previews only. `plasma.nix` makes it the current one and Plasma's default light and dark one. The role installs Colloid's Plasma style through a script that removes the SVGs' stale colour stylesheets. Widgets stay Breeze, not Kvantum.

**Why:** with no Global Theme set, Plasma assumed Breeze, so its light/dark switch in the tray went to Breeze Dark and dropped Colloid. Colloid's own Global Theme sets Kvantum widgets. The panel, dock and tray icons were light under ColloidDark because many of Colloid's SVGs carry extra copies of the colour stylesheet with Breeze Light's colours: Plasma replaces only the first, and the later copies win. That bug is in the Plasma style itself, so Kvantum would not have fixed it.


## 29. Papirus icons; no Brightness & Color in the tray; the Arch logo on the launcher

**Decision:** the icons are Papirus-Dark (Arch's `papirus-icon-theme`, installed by the `theme` role); the Colloid icon themes are removed, and the Colloid icon repo is kept for the cursors. `plasma.nix` lists the tray's items without `org.kde.plasma.brightness`, and sets the launcher's icon to `/usr/share/pixmaps/archlinux-logo.svg` (from `filesystem`).

**Why:** Colloid's app icons (Files, Firefox, Settings) are pictures on white tiles, and its Dark set reuses the light ones, so the dock stayed light under a dark theme; they are embedded PNGs, so they can't be recoloured. Brightness & Color carries Plasma's light/dark switch, which has nothing to switch between with one Global Theme for both, and Plasma 6.8 has no setting to hide just that row; brightness and Night Light stay in System Settings. Colloid's Plasma style draws the launcher's `start-here-kde` icon as an Apple logo.

## 30. Git identity and GitHub login; setup reminders at login

*Amended by 43:* there is no reminder at login; signing in is a step in [maintenance: Reinstalling](maintenance.md#reinstalling).

**Decision:** `git.nix` sets the name and GitHub's noreply address, and includes an untracked `~/.config/git/local` for anything private. `gh` comes from home-manager over HTTPS and is git's credential helper for github.com. Signing in (`gh auth login`) stays a one-time step by hand. `notices.nix` shows a reminder at each desktop login until it's done. Further one-time user steps go in the same place, as offline checks ([#61](https://github.com/cqkh42/llangvilla/pull/61)).

**Why:** a fresh machine couldn't commit or push. A token in the repo or on the stick would break 2, so the login can't be automated, and a step that lives only in the docs is easy to miss after an install. The reminders run in the user's session, not as root checks writing to `/etc/motd.d`, because only the session sees the user's keyring and home.

## 31. Firefox: Colloid's Firefox theme in a declared profile

**Decision:** the `theme` role copies Colloid-gtk's Firefox theme (`src/other/firefox/chrome`, from the pinned GTK commit) to `/usr/share/llangvilla/firefox-chrome` (`theme.json`, `firefoxChrome`). `firefox.nix` declares Firefox's profile, named after the login user (`host.json`), with home-manager (`programs.firefox`, `package = null`: Firefox stays pacman's), links its `chrome/` to that directory, and sets the prefs the theme needs, plus dark mode, tabs in the title bar and KDE's file dialogs.

**Why:** Firefox draws its own toolbars and tabs, so the GTK theme alone left it looking like stock Firefox. The theme has to be in the profile, and a profile Firefox creates itself has a random name and only exists after first launch, after the config's first run; a declared profile is in place before then. The CSS comes from the checkout Ansible already pins, so it can't drift from the GTK theme. On a machine where Firefox already made a profile, home-manager's `profiles.ini` makes the new profile the default; the old one stays on disk (`about:profiles` opens it).

## 32. A scope rule and session hygiene for Claude

**Decision:** `CLAUDE.md` says what this repo is for (one home PC, weekly changes at most, nothing exposed) and asks for the simplest thing, a reason for each new moving part, and ranked lists with a recommendation on what to skip. It also asks Claude to suggest a fresh session after a PR merges or the topic changes, to say when a session has grown long, and to use subagents for broad read-only sweeps and independent parallel work. There is no hook to enforce it.

**Why:** a review of nine sessions (25–27 November 2026) found that two long sessions made up about 70% of the cost, and that "do all of it" and "anything else?" prompts grew the shell, the VM test and the docs beyond what one PC needs. The prompt that worked best set this context up front. A `UserPromptSubmit` hook that checks the transcript's size was left out: merged PRs, which the rule covers, drove the long sessions, and the transcript's size is a rough stand-in for the context's size.

**Would change if:** sessions still run long without a nudge from Claude; then add the hook.

## 33. A branch rule on main: the checks must pass; auto-merge

*Replaced by 36.*

**Decision:** a ruleset on `main` requires the Lint jobs (`shellcheck`, `config`, `home`) and the VM test (`vm-install`) to pass before a pull request merges, and the repo allows auto-merge, so a PR can be queued to squash-merge once they pass. Branches don't have to be up to date with `main` first. Repository admins can bypass the rule, so a direct push to `main` still works. The VM test workflow now starts on every pull request, and its `changes` job skips `vm-install` when nothing outside Markdown changed in `installer/`, `config/`, `vm/` or the workflow itself.

**Why:** auto-merge only waits for required checks; with none, GitHub won't queue a PR whose checks are still running. A required check from a workflow filtered out by `paths` never reports, so a docs-only PR would wait forever; a skipped job counts as passed. The Dependabot follow-up merges through the API when Lint passes, which now also needs `vm-install`'s skip to have reported; the `changes` job takes seconds and Lint about a minute.

## 34. The top bar: Papirus tray icons, a trimmed tray, Panel Colorizer

**Decision:** the `theme` role no longer copies Colloid's Plasma style icons, so the tray draws Papirus-Dark's. `plasma.nix` keeps notifications, media and volume in the tray, puts network (the machine is wired), clipboard, devices, Bluetooth, keyboard layout and battery behind its arrow, and turns the rest of Plasma 6.8's defaults off. The weather (BBC Weather, the place in `host.json`, in °C and mph) is a panel widget beside the clock, not a tray item; its place is written after its provider, or it asks for a location until Plasma restarts. A new `plasma_widgets` role builds [Panel Colorizer](https://github.com/luisbocanegra/plasma-panel-colorizer) and its C++ plugin from a pinned release into `/usr`. `plasma.nix` puts it, hidden, on the top bar, with settings for a bar 20% opaque over a blur, and an accent tint behind an icon on hover (no icon shadow or glow: a dark shadow doesn't show on the dark bar, and an accent glow looked backlit). It also sets the magic lamp, a 100-entry clipboard, and English bank holidays, moon phases and week numbers in the clock's calendar. The upstream check watches Panel Colorizer's releases.

**Why:** the tray looked flat because Colloid's style icons (thin line drawings) win over the icon theme. It also showed about fifteen items, most of them useless on a desktop with no battery, camera or input methods. The weather item had no place, so it showed nothing, and plasma-manager can't configure tray items (the tray is a containment of its own), so it moved beside the clock. Panel Colorizer is the most used and most actively maintained widget for this look, and the blur needs its plugin. The plugin is built against Arch's Qt, like everything Plasma loads (3), not taken from Nix, and is rebuilt whenever Qt, Plasma or LayerShellQt change version, since upstream warns a stale build can crash Plasma. The panel's script adds the widget instead of listing it among the panel's widgets: plasma-manager installs Nixpkgs' build of any widget listed there, and Plasma loaded that one instead (the VM caught it). Its own Panel Colorizer module writes an older version's settings anyway. KDE Control Station was considered and set aside: it adds a second place for the same controls and doesn't replace the tray.

## 35. Phinger cursors

**Decision:** the cursor is Phinger light (`phinger-cursors-light`, white), 24 px, set in `theme.json`. The `theme` role downloads Phinger's release archive, pinned by tag and SHA-256 in its defaults, and unpacks only that variant into `/usr/share/icons`. The Colloid cursors and the checkout of the Colloid icon repo, kept only for them since decision 29, are removed. The upstream check watches Phinger's releases and computes the new archive's SHA-256.

**Why:** the Colloid cursor's flat-cut shapes weren't liked; Phinger was picked from a side-by-side of Colloid, Breeze, Bibata and Phinger. Phinger isn't in the Arch repos, and its repo holds only the SVGs (building needs its own toolchain), so the release archive is used; upstream publishes no hashes, so the pin carries one. White, like the Colloid cursor it replaces, stands out on the dark desktop.

## 36. `develop` for work, `main` for releases

**Decision:** every commit on `main` is a release: the machine clones and pulls `main` (unchanged). Work, Dependabot included, goes to `develop` by squash-merged PR once lint passes. A release is a PR from `develop` into `main`, merged as a merge commit, with the VM test as a required check; it runs on every PR into `main` and no longer on PRs into `develop`. Two rulesets enforce it with no bypass. Nix bumps now merge themselves like the others, replacing that part of 15 and 20. Replaces 33: no admin bypass, no squash into `main`, and no `changes` job, since every PR into `main` is a release and gets the full test ([#39](https://github.com/cqkh42/llangvilla/issues/39)). `main` stays the default branch, as the installer clones it and scheduled workflows run there; PRs have to pick `develop` as their base.

**Why:** merging was inconsistent: the VM test wasn't required, so after twenty minutes' wait PRs were merged with it red or unfinished (#50, with the VM test failing), and once it was required (33), by an admin bypass. Work PRs still waited twenty minutes for a test of one change rather than of what the machine would run. Small changes should merge quickly; what the machine runs should be tested as a whole. A `stable` branch that `apply.sh` tracked, fast-forwarded automatically after a green run on `main`, did the same with a new branch, a promote workflow and a change to `apply.sh`; a merge queue is for many people merging at once and would put the twenty minutes on every merge. Merge commits keep `develop` and `main` on one history, so releases never conflict.

## 37. Konsole, zsh and Starship; one terminal palette

**Decision:** Konsole stays the terminal. zsh is the login user's shell: the package from pacman and the shell set by a `login_shell` role that runs after `home_manager`; home-manager writes its config with no framework (`package = null`). Starship (powerline blocks on two lines), fzf and the other command-line tools (eza, bat, fd, ripgrep, zoxide, fastfetch, delta) come from Nix. The terminal's 16 colours are one Konsole scheme, `ColloidDark`, built only from Colloid's palette, and every tool in the terminal uses the ANSI names. No tmux.

**Why:** Dolphin's and Kate's terminal panels are Konsole, so another terminal would mean two to style; plasma-manager configures Konsole declaratively. A login shell must be in `/etc/shells` and start even if the Nix store is broken, so zsh can't be Nix's; switching after `home_manager` means a failed switch leaves bash, not a bare zsh. Colloid has no Konsole scheme and its Plasma scheme only names a few colours (its reds and greens are Breeze's), so the scheme takes Colloid-gtk's palette, which has every hue in a dark and light shade. With the colours in one place, Starship, fzf, eza, bat and delta follow it without palettes of their own (bat and delta through their `ansi` theme). The VM test checks that the desktop session still gets home-manager's variables through zsh's `.zprofile`.

## 38. SSH always on, with password login

**Decision:** the installer always installs `openssh` and enables `sshd` with Arch's stock settings, so `USER_NAME` logs in with a password; root can't. There are no SSH settings: `ENABLE_SSH`, `SSH_KEYS_URL` (the install-time key fetch), `SSH_AUTHORIZED_KEYS` and `SSH_PASSWORD_AUTH` are gone, with the key-only drop-in and its fallback. The VM test logs in with its test password, through `SSH_ASKPASS` ([#90](https://github.com/cqkh42/llangvilla/issues/90)).

**Why:** SSH is rarely used on this machine, but the VM test needs it, so one path for both is the least code, and the test then checks what the machine runs. Four settings, a network fetch that could fail and a silent fallback to passwords were there for key login nobody needed. The cost is an `sshd` on the LAN that is only as strong as the login password, behind the router's NAT and the firewall's SSH rate limit (11), which now has something to protect. This is the one listening service that isn't a deliberate choice per service, unlike the rest of 11.

## 39. Two kernels, not a setting

**Decision:** the installer always installs `linux` and `linux-lts`, with a systemd-boot entry for each and `linux` as the default. `KERNELS` is no longer a setting ([#85](https://github.com/cqkh42/llangvilla/issues/85)).

**Why:** the LTS entry is the one undo that covers `/boot`: the ESP is FAT and outside the btrfs snapshots (10), so a mainline kernel that won't boot is otherwise a trip to the stick and `arch-chroot`. It costs about 150 MB and a second initramfs build per kernel upgrade. Nobody needed another set of kernels, so a free-form list with its validation was a setting with one value.

## 40. No dry run

**Decision:** `apply.sh` has no `--dry-run`, and roles need not support Ansible's check mode: the home-manager build-only task, the `check_mode: false` markers and the VM test's dry-run step are gone. A change is tried in the VM (`make vm-config`, or the full VM test), not on the machine ([#83](https://github.com/cqkh42/llangvilla/issues/83)).

**Why:** a second mode that every role had to support, fragile with `command` tasks and with tasks that read what earlier ones create, for a check the VM already does better: it applies the change for real. On the machine, a bad apply is undone with the snapshot taken before it (10).

## 41. One plain FAT32 stick, no Ventoy

**Decision:** the stick is one FAT32 partition holding the custom ISO's files and `arch-autoinstall/`, built as an image without root and written with `dd` by `build-usb.sh` (`ENV_FILE DISK`). Ventoy, its pin and upstream check, `ventoy.json`, the stick syncing and the `curl | bash` and `eval` modes are gone, and so is `test-vm.sh --stick`. The VM test boots the same image as a USB disk ([#74](https://github.com/cqkh42/llangvilla/issues/74)). Replaces 19.

**Why:** the stick holds one ISO, so Ventoy's menu bought nothing but a pinned tool to watch, a stick to sync and an open question about upgrading it. The Arch live system finds its files by a marker file on any removable partition, so the extracted ISO boots as it is on UEFI, which `install.sh` already requires. The custom ISO stays, so the install still needs no typing, and the stick is erased and rewritten every time instead of kept in sync, with your filled-in `autoinstall.env` kept in the checkout (ignored by git).

## 42. The VM test keeps its spine and the checks for past silent bugs

**Decision:** `vm/test-vm.sh` installs, checks the base system, runs the real first boot, applies again expecting `changed=0`, reboots, logs in and re-applies. Beyond that it checks a result only where a change once succeeded without landing, with the decision each check comes from (`check_past_bugs` and the desktop login). `vm/checks/config.sh`, the fake-snapshot pruning test, the firewall, zswap, mirror and man-page checks, and the `--baked` and `--no-firstboot` options and the `live` and `ssh` commands are gone ([#73](https://github.com/cqkh42/llangvilla/issues/73)).

**Why:** most of the checks restated what a task already guarantees (if it failed, the play failed), so every visible config change meant editing the test too, and several PRs only fixed the test. The debug modes were for occasional manual use and cost code and docs all the time. A real stick is no longer tried in the VM; it is proved when it is used.

## 43. No notices of our own: Plasma warns, the docs remind

**Decision:** the housekeeping checks (firmware, disk health, the apply reminder), their `/etc/motd.d` notices and `notices.nix`, which showed them and the GitHub sign-in reminder at desktop login, are gone. Plasma warns instead: `plasma-disks` (already in the base) when SMART says a disk is failing, and Discover's tray icon when fwupd finds firmware updates. Discover is installed without `packagekit-qt6`, so it can't see Arch packages and `apply.sh` stays the only upgrade path (4). Home-manager's own `autoExpire` user timer replaces the Nix cleanup unit, with the same 30 days. Applying and `gh auth login` are routine tasks in `docs/maintenance.md`, not nudges. The installer's first-boot failure notice stayed until 48 ([#80](https://github.com/cqkh42/llangvilla/issues/80)). Replaces 24.

**Why:** about 250 lines of scripts, generated units, a login script and VM checks for five messages, two of which stock Plasma components already give. The apply reminder nagged about a habit, and the sign-in reminder about a one-off that a failed push reports anyway; keeping either alone would keep the whole notice path. Lost: alerts for btrfs error counters and scrub results, which no stock component shows; the scrub still runs monthly and logs its result, and the real answer to a dying disk is backups (#20).

## 44. Nix stays, on unstable with weekly bumps

**Decision:** Nix and home-manager stay for the user layer (3), on nixpkgs unstable, home-manager master and plasma-manager trunk with Dependabot's weekly bumps (15), and will take the rest of the dotfiles too (#15). The `nix` role's `nix-users` group tasks are gone ([#76](https://github.com/cqkh42/llangvilla/issues/76)).

**Why:** Nix is kept for an immutable, reproducible home: dropping it for plain files copied by Ansible would lose read-only dotfiles, pinned tool versions and generation rollback. Release branches were considered and turned down: new versions every week are wanted, and the lock still pins each one. Arch's Nix already lets every local user use the daemon, so the group was never needed.

## 45. The installer's settings are the secrets only

**Decision:** `autoinstall.env` holds `WIFI_SSID`, `WIFI_PSK` and `PASSWORD_HASH`. The machine's facts (host name, timezone, locale, keymaps, user, repository) and the test knobs (`TARGET_DISK`, `CONFIRM_SECONDS`, `ON_FAILURE`, `CONFIG_REPO_URL`) are a fixed block at the top of `install.sh`, which the stick's file is sourced after and can override. `WIFI_HIDDEN`, `NONBLANK_DISK`, `EXTRA_PACKAGES`, `LOCK_ROOT`, `CONFIG_REPO_BRANCH`, `CONFIG_ENTRYPOINT` and `FIRSTBOOT_REBOOT_AFTER` are gone: the root account is always locked, a disk with data always needs `YES`, the hook always runs `config/apply.sh` from the default branch and reboots once. `--check` only looks for placeholders, the hash and the Wi-Fi password length, and `make lint-env` is gone ([#82](https://github.com/cqkh42/llangvilla/issues/82)). Follows 21, 38 and 39.

**Why:** most settings had one value forever, yet each carried a default, a validation rule, a code path, a README row and a template line. A fixed value in one place is the same seam to the config (1), and the user and host name were already public in the template and `host.json`. The VM test overrides what it must through the same file, so nothing new was needed for it. The `YES` guard and the countdown stay: they stop a disk being wiped by mistake.

## 46. `apply.sh` keeps its core: lock, pull, snapshot, upgrade, apply

**Decision:** `apply.sh` no longer reports re-logins or services on replaced libraries, only a kernel upgrade ("reboot when convenient"). It no longer fetches the Arch news or keeps `/var/lib/llangvilla/last-upgrade`: reading the news is a step in `docs/maintenance.md`. `--no-upgrade` is gone, so every run snapshots and upgrades, and ansible is installed by the same `pacman -Syu`. Its own log files in `/var/log/llangvilla/` are gone too: a manual run's output is on the terminal, and first boot's is in the unit's journal. The lock, the stale pacman lock removal and the snapshot stay ([#77](https://github.com/cqkh42/llangvilla/issues/77)). Amends 5.

**Why:** after a weekly upgrade on a desktop the answer is nearly always "reboot when convenient", so the scan of every process for replaced libraries told you little; a missing kernel module directory is the one case that bites. The news pause was 20 seconds just before `--noconfirm`, easy to miss, and needed an embedded Python program and a stamp file. Skipping the upgrade is the partial upgrade that 5 rules out, and its only other use, the VM test, stopped needing it in 42. The stale-lock removal stays because first boot is unattended and retries every boot: a lock left by a power cut would fail it forever.

## 47. No Panel Colorizer: Plasma's own translucent top bar

**Decision:** replaces the Panel Colorizer part of 34. The `plasma_widgets` role, Panel Colorizer's settings in `plasma.nix`, its upstream check and its two VM checks are gone. The top bar uses Plasma's `translucent` panel opacity, blurred by KWin's blur effect; icons get Plasma's normal hover highlight, not an accent tint ([#75](https://github.com/cqkh42/llangvilla/issues/75)).

**Why:** it was the only thing built from source (a C++ plugin compiled with CMake against Arch's Qt), rebuilt on every Qt or Plasma upgrade, and the one part that could crash Plasma after an ordinary `pacman -Syu`. All that for a 20% wash and a hover tint; Plasma's built-in translucency is close enough. Its removal needed no cleanup tasks: the machine has never been built (as in #84).

## 48. No first-boot failure notice

**Decision:** replaces the notice part of 6 and the last of 43. The first-boot hook no longer writes a failure notice to `/etc/issue.d` and `/etc/motd.d`; it is just the clone and `apply.sh` ([#89](https://github.com/cqkh42/llangvilla/issues/89)).

**Why:** first boot happens once per reinstall, with the owner watching. Its output is on the console as it runs, a failure means no reboot and stock Plasma at the login screen, the unit retries every boot and shows in `systemctl --failed`. The notice only helped an unwatched first boot.
