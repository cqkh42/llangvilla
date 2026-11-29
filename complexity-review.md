# Complexity review

A review of where this repo is complex, and where that complexity buys little, given what it is for: **one home PC, one user, no internet exposure, config changed weekly at most.** Written for discussion, not to be merged.

## How big it is

Roughly 6,400 lines tracked, without the images:

| Area | Lines | Main files |
|---|---|---|
| Installer | ~1,150 code, ~350 docs | `install.sh` 601, `build-usb.sh` 482, `build.sh` 35 |
| Config (Ansible) | ~1,100 | 11 roles; `theme` 272, `login_screen` 134, `housekeeping` 109 + 3 scripts |
| Config (Nix) | ~550 | `flake.nix`, 8 modules; `plasma.nix` 287 |
| `apply.sh` | 218 | |
| VM test | ~1,200 incl. docs | `test-vm.sh` 850, `checks/` 175, README 160 |
| CI and automation | ~450 | 4 workflows, Dependabot, `upstream-check.sh` 150, `check-links.py` 70 |
| Docs | ~1,300 | `decisions.md` (36 decisions), 4 READMEs, `maintenance.md`, `design.md` |

About a fifth of the repo configures the machine directly: the playbook roles and the Nix modules. The rest installs it, tests it, keeps it up to date, or documents it.

---

## Part 1: The 5 most complex parts

### 1.1 The VM test (`vm/test-vm.sh` + `vm/checks/` + its workflow)

**What it is.** 850 lines of bash plus 175 lines of on-VM checks: the largest file in the repo. It has seven subcommands (`all`, `install`, `check`, `config`, `boot`, `ssh`, `live`, `clean`) and options like `--stick`, `--baked` and `--no-firstboot`. It snapshots the working tree into a bare git repo and serves it to the VM over "dumb HTTP". It also plants fake btrfs snapshots to test pruning, installs `cowsay` to test `packages_remove`, starts each housekeeping service and greps the journal, sets up a test-only autologin to check the desktop, and asserts about 60 files and settings one by one.

**Is it justified?** **Partly.** The core of it has earned its place. The installer wipes disks and first boot runs before the login screen, so a VM is the only safe way to try either, and the "second apply changes nothing" check catches real bugs. But most of the 850 lines go further:

- `checks/config.sh` mostly asserts that Ansible did what the task says (`test -d /usr/share/aurorae/themes/Colloid-dark` after a task that creates it). That tests Ansible, not the config, and every theme tweak means updating it.
- The snapshot-pruning, `packages_remove` and housekeeping-service tests each cover a few lines of code at the cost of tens of lines of test.
- `--stick`, `--baked`, `live` and `--no-firstboot` are for occasional manual debugging, which you rarely do.

**How to reduce it.** Keep one path: build, install, first boot, apply a second time (`changed=0`), reboot, `systemctl is-system-running`, display manager active, one screenshot. Drop `checks/config.sh`, except perhaps the 3–4 checks for things that broke before (the stale-stylesheet check, `qdbus`). Drop the fake snapshots, `cowsay` and the housekeeping journal greps. Drop `--stick`, `--baked`, `live` and `ssh`, and use `boot` and a plain `ssh -p 2222` instead. **Estimate: 850 + 175 lines down to ~300.**

### 1.2 The USB and ISO pipeline (`build-usb.sh`, `build.sh`, Ventoy)

**What it is.** A custom Arch ISO built with `mkarchiso` inside a privileged Docker container, cached and keyed on a hash of the scripts. Ventoy is downloaded and checked against a pinned SHA-256 (which the upstream check tracks weekly). The script validates and wipes the USB disk, mounts it through udisks, compares the ISO on the stick with the local build by SHA-256, and writes `ventoy.json`. Its stdout is kept on fd 3 so you can `eval "$(...)"` it, and it can also run from `curl | bash`. On the stick, `install.sh` can hand over to a newer `install.sh` it finds there. About 520 lines, plus most of the 344-line installer README.

**Is it justified?** **Mostly not, for how often it runs.** A reinstall happens perhaps once a year, maybe never. The zero-touch goal is reasonable. But a custom ISO, Docker, Ventoy, an ISO cache and a stick-sync tool are a lot of machinery to avoid about two minutes of typing at a live prompt. Each one is also a dependency to keep current (Ventoy's pin, the `archlinux:latest` image, the 90-day ISO-age warning).

**How to reduce it.** Use the **stock Arch ISO** written to the stick with `dd`, and keep `install.sh` and `autoinstall.env` on a second small partition or fetch them. archiso's `script=` boot parameter can run a script from a URL, or you type one `curl … | bash` line at the live prompt. That removes `build.sh`, Docker, Ventoy, the ISO cache and its stamp, and most of `build-usb.sh`. If you want "plug in and walk away", a short shell script that `dd`s the official ISO and copies the env file is ~40 lines. A further step: `archinstall` with a saved JSON config is the officially supported zero-touch route, with the first-boot hook as a custom command. **Estimate: ~500 lines and three external dependencies gone.**

### 1.3 Building the theme from source (`theme` and `plasma_widgets` roles, `install-plasma-style.py`, `login_screen`)

**What it is.** Colloid KDE and GTK are checked out at pinned commits. The theme parts are copied by hand, with "stamp" files per commit and delete-the-old-files-first logic. A Python script rewrites Colloid's SVGs to strip stale stylesheets, and the repo carries its own Global Theme package. Phinger cursors come from a release tarball with a SHA-256 that the upstream check computes. Panel Colorizer's C++ plugin is built with CMake against the installed Qt, and its build stamp hashes the Qt and Plasma package versions so it rebuilds after an upgrade. On the login screen, the role reproduces Plasma's `ColorSchemeHash` behaviour to stay idempotent. About 550 lines across the roles, plus their share of the upstream check, the VM checks and decisions 28, 29, 31, 34 and 35.

**Is it justified?** **The goal is; the method mostly isn't.** The Mac-like look is the main point of the machine (see `design.md`), so some complexity is earned. The stale-stylesheet fix is a real upstream bug with no easier workaround. But pinned checkouts, per-commit stamps, cleanup of old files and rebuilding against library versions all re-implement a package manager by hand. Panel Colorizer is the riskiest part: a native plugin that upstream warns can crash Plasma after an upgrade, there for a blur effect on the top bar.

**How to reduce it.**
- Install Colloid, Phinger and Panel Colorizer as **packages**: each is in the AUR (or, for Phinger, available as a prebuilt package). An AUR helper (`paru`) in the `packages` role turns ~200 lines of checkout, copy and stamp logic into a list. Updates arrive with `-Syu` and need no upstream-check issue. The trade-off is trusting AUR maintainers, which is worth an explicit decision.
- Keep `install-plasma-style.py`, but run it as a pacman hook or after the package installs. Better still, report the bug upstream so it can go away.
- **Consider dropping Panel Colorizer.** The top bar's translucency is the only thing it adds, and it is the one part that can break the desktop on an ordinary upgrade.
- On the login screen, set `ColorScheme` once with `force: false`-style logic, or just accept one changed task. The hash dance is there only to keep the idempotency test green.

**Estimate: ~300 lines, plus three upstream-check sections.**

### 1.4 Two configuration systems: Ansible for the system, Nix home-manager for the user

**What it is.** Nix is installed on Arch only for the user layer. That brings a flake, a lock with three inputs (nixpkgs unstable, home-manager master, plasma-manager trunk), a Nix daemon role, a Nix store cleanup timer, a `qdbus` symlink shim so plasma-manager works on Arch, `HOME_MANAGER_BACKUP_OVERWRITE`, a CI job with a Nix store cache, nixfmt, Dependabot for the flake, and a dry-run branch in the `home_manager` role. Two JSON files (`theme.json`, `host.json`) exist mainly so the two systems can share facts.

**Is it justified?** **Debatable. Probably yes for plasma-manager, not for the rest.** plasma-manager is the best declarative way to lay out Plasma panels and widgets, and doing that in Ansible means `kwriteconfig6` calls or Plasma scripts. But it costs two languages, two dependency streams that move weekly, and about a GB of Nix store. The other modules (`git`, `gh`, `shell`, `gtk`, `firefox`, `apps`) are a few lines each and would be just as short as Ansible `ini_file`/`copy` tasks or plain dotfiles.

**How to reduce it.** Don't migrate now: it's the most expensive change on this list. If you ever revisit it, there are two options:

- **(a)** Keep Nix only for `plasma.nix`, and move the small modules to Ansible or a `dotfiles/` folder.
- **(b)** Drop Nix and handle Plasma with `ini_file` tasks plus one Plasma script for the panel layout.

Short term, pin the flake inputs to release branches (`nixos-25.11`, `release-25.11`) rather than unstable/master/trunk. That cuts the weekly churn that Dependabot, CI and the VM test exist to absorb.

### 1.5 `config/apply.sh`

**What it is.** 218 lines: a `flock`, a log file kept with rotation, a self re-exec after `git pull`, and an embedded Python RSS parser for Arch news with a 20-second pause. It also takes btrfs snapshots and rotates them, removes a stale pacman lock, scans `/proc/*/maps` for deleted libraries to report needed restarts, offers a `--dry-run` mode, and writes a stamp for the reminder timer.

**Is it justified?** **Half of it.** Pull and re-exec, `-Syu` before the playbook, and the snapshot before an upgrade are all good value. The rest is low value for one person at the keyboard:

- The restart report: rebooting after an upgrade is the simple answer, and the script already detects a kernel change.
- The Arch news parser: `paru` shows the news before upgrading, or you can bookmark the page.
- The stale-lock removal: rare, and pacman's error message says what to do.
- Log rotation: journald or a plain `tee` covers it.
- `--dry-run`, with its own `home_manager` branch and VM test.

**How to reduce it.** Keep pull and re-exec, the lock, the snapshot, `-Syu` and `ansible-playbook`. Drop `report_restarts` (or reduce it to the kernel check), `arch_news`, the stale-lock removal and `--dry-run`. If you install `snap-pac`, it snapshots before *every* pacman transaction, not just those made from `apply.sh`. Decision 10 dropped snapper *and* snap-pac, because `snapper rollback` doesn't fit the layout. Using only snap-pac's pre-snapshots might still work, but it needs snapper's config, so it may not be simpler. **Estimate: 218 lines down to ~90.**

---

## Part 2: The 5 areas with the lowest return on their complexity

### 2.1 The two-branch release flow (`develop` → `main`, rulesets, merge-commit rules)

**What it is.** Work goes to `develop` by squash-merge. A release is a PR from `develop` into `main`, merged with a merge commit (never a squash, or the next release conflicts) and gated on the 20-minute VM test. Two rulesets with no bypass enforce it, and CLAUDE.md, `maintenance.md` and decision 36 spell it out.

**Value delivered.** It protects the machine from pulling a broken `main`. But the machine only pulls when you run `apply.sh` by hand, a snapshot is taken first, and you are the only contributor. Decision 36 shows the real problem was red PRs being merged anyway. That's a discipline problem, and two branches solve it at the cost of a permanent process.

**Justified?** **No, for one person.** It is the most process-heavy part of the repo, and every future change pays for it, including the "always pick `develop` as the base" trap.

**How to reduce it.** One branch, `main`. Lint is required on PRs. The VM test runs on demand, plus on PRs that touch `installer/` or `vm/`, and you start it by hand before merging anything that touches `config/`. If you want a "known good" marker, tag it (`git tag good-2026-11`), and `apply.sh` can pull a tag if you ever need that.

### 2.2 Dependency automation (Dependabot ×3, the auto-merge workflow, `upstream-check.sh`, the weekly VM run)

**What it is.** Dependabot opens weekly grouped PRs for Actions, the linters and the Nix flake. A `workflow_run` workflow merges them through the API when Lint passes, then dispatches Lint again. A 150-line script checks Colloid, Phinger, Panel Colorizer and Ventoy every week, downloads release archives to compute SHA-256s, and opens or updates issues. A scheduled weekly VM test runs on `main`.

**Value delivered.** Low. A home desktop doesn't need its linters or Actions bumped weekly. Theme updates are cosmetic and optional. The Ventoy pin matters only when you build a stick. The result is more PR and issue traffic than your own weekly changes, and the Nix bumps are what make the VM test necessary in the first place.

**Justified?** **No.**

**How to reduce it.**
- Set Dependabot to **monthly**, and keep only the flake (or nothing, and run `nix flake update` when you choose).
- Delete `dependabot-automerge.yml` and merge the one monthly PR by hand.
- Delete `upstream-check.sh` and its workflow. Bump a theme when you want a visual change. If the theme moves to the AUR (1.3), the check has nothing left to watch anyway.
- Drop the weekly VM schedule, or make it monthly. Arch drifting under the installer only matters on the day you reinstall, and you can run the test then.

**Estimate: ~250 lines and most of the repo's automated noise.**

### 2.3 Home-made monitoring and notices (`housekeeping` checks, the motd, `notices.nix`)

**What it is.** Three custom scripts on timers: a firmware check through fwupd, a disk check (SMART, btrfs error counters, scrub results) and an "apply overdue" reminder. Each writes `/etc/motd.d/llangvilla-*`. An autostart script in Nix then turns those files into critical desktop notifications, retrying for 30 seconds and logging to the journal so the VM test can read it, plus a `gh auth` reminder. The first-boot script writes its own failure notice too.

**Value delivered.** A SMART warning is valuable. The rest overlaps with what Plasma already does:

- **`plasma-disks`** monitors SMART and shows a desktop notification when a disk is failing. It is **already installed** (`installer/packages.txt`), so the custom SMART check duplicates it today.
- Firmware: decision 4 dropped Discover on purpose, so the plain alternative is running `fwupdmgr get-updates` now and then.
- The "you haven't run apply.sh in 14 days" reminder is a nag for something you do anyway.

**Justified?** **Mostly no.** It is a custom notification bus built from timers, motd files and an autostart script.

**How to reduce it.** Rely on `plasma-disks`, check firmware by hand, and keep the `btrfs-scrub@-.timer` (one task). Delete the three check scripts, their services and timers, the motd files and `notices.nix` (except perhaps the `gh` reminder, which you could also drop: you'll find out the first time you push). Keep `paccache.timer`. The Nix GC can become `nix.gc` in home-manager, or one timer. **Estimate: ~250 lines across Ansible, Nix and the VM test.**

### 2.4 Documentation volume and the decision log

**What it is.** About 1,300 lines of docs for about 2,900 lines of code: 36 numbered decisions (several already "Replaced by"), four READMEs (`installer` at 344 lines, `config` at 296), a maintenance guide made of tables, and a design doc. A 70-line link checker reproduces GitHub's anchor-slug rules so the cross-links between them stay valid. Most comments in the code also cite decision numbers and README sections.

**Value delivered.** Some docs are essential: how to reinstall, how to apply, and why btrfs or why no menu bars. But every small change now means updating the code, a comment, a README section, a decision, sometimes the maintenance table, and the link checker. Docs this heavily cross-linked need tooling to keep them consistent, which is the sign there are too many.

**Justified?** **About a third of it is.**

**How to reduce it.** Aim for one README per part with **how to use it** (a screen or two each), and `decisions.md` as one paragraph per *live* decision, with replaced ones deleted (git history keeps them). Fold `maintenance.md` into the READMEs. Drop `check-links.py` and `make lint-docs` once there are few enough links to check by eye. Stop citing decision numbers in code comments. **Estimate: 1,300 lines down to ~400.**

### 2.5 Installer settings and validation (`autoinstall.env`, `check_config`, `make lint-env`)

**What it is.** `autoinstall.env` has 25 settings: `NONBLANK_DISK`, `ON_FAILURE`, `CONFIRM_SECONDS`, `TARGET_DISK`, `KERNELS`, `EXTRA_PACKAGES`, `WIFI_HIDDEN`, `X11_KEYMAP`, `LOCK_ROOT`, `ENABLE_SSH`, `SSH_KEYS_URL`, `SSH_AUTHORIZED_KEYS`, `SSH_PASSWORD_AUTH`, `CONFIG_REPO_BRANCH`, `CONFIG_ENTRYPOINT`, `FIRSTBOOT_REBOOT_AFTER` and more. `check_config` validates each one with regexes (40 lines), and `make lint-env` tests that the validator accepts a filled-in template and rejects the raw one. Several settings only exist so the VM test can override them.

**Value delivered.** Low. The machine has one disk, one user, one keymap, one repo and one entrypoint. Most of these settings will only ever have one value. Only the secrets (Wi-Fi password, password hash) genuinely differ from the repo, and the separation rule ("the installer must not know about the config") doesn't need `CONFIG_ENTRYPOINT` to be configurable.

**Justified?** **No.** It is the flexibility of a general-purpose installer, kept up for a single machine.

**How to reduce it.** Hard-code the machine's values in `install.sh` (or `host.json`). Keep only `WIFI_SSID`, `WIFI_PSK` and `PASSWORD_HASH` in the env file, with a three-line check that the placeholders are filled. Keep the "disk isn't blank, type YES" guard and the countdown, which are cheap and protect against real accidents. The VM test can override the rest with a couple of environment variables. **Estimate: ~120 lines across `install.sh`, the Makefile, the template and the README.**

---

## And about 8 more worth a look

Not detailed here:

- `apply.sh --dry-run` and its check-mode branches.
- The "Retired: remove X" tasks, and the `packages_remove` machinery with its test.
- Two kernels (`linux` and `linux-lts`).
- ufw on a LAN behind NAT. It's cheap, so probably keep it.
- `make lint-shell` extracting the first-boot heredoc to ShellCheck it.
- The CI Nix store cache.
- The first-boot failure notices in `/etc/issue.d` and `/etc/motd.d`.
- The SSH key fetching and key-only toggling in the installer.

## If I were to pick an order

Ranked by lines removed per hour of risk:

1. **2.2 Dependency automation.** Mostly deletions, no effect on the machine.
2. **2.1 Release flow.** A settings change plus a doc edit, and it makes every later change cheaper.
3. **2.3 Monitoring and notices.** Deletions, replaced by Plasma's own tools.
4. **1.1 VM test trim.** Large saving, and it gets easier after 2.3 and 1.5.
5. **2.4 Docs.** Best done last, so it describes the slimmer repo.

I'd **hold** 1.4 (Ansible + Nix): it's the costliest change and the current setup works. I'd only take 1.3 (the theme via the AUR) after an explicit decision about trusting AUR packages.
