# llangvilla

Configuration for one machine: a Dell OptiPlex desktop (`optiplex`) running Arch Linux with KDE Plasma. What it should look like is in [`docs/design.md`](docs/design.md).

| Part | What | Runs |
|---|---|---|
| [`installer/`](installer/README.md) | A USB stick that wipes the machine and installs a clean base system | On a reinstall |
| [`config/`](config/README.md) | `apply.sh`: Ansible for the system, then Nix home-manager for the user's home | On first boot, then by hand |
| [`vm/`](vm/README.md) | Runs both from the working tree in a QEMU VM | Before changes reach the machine |

The only link between installer and config is the first-boot hook: the new system clones this repo to `/opt/llangvilla` and runs `config/apply.sh` once, before the login screen. The installer knows nothing about Ansible, and the config relies on the base packages (`installer/packages.txt`), not on installer settings. A package goes in the base only if the machine needs it to boot to a usable desktop.

The repo is public: first boot clones it without credentials. Secrets (Wi-Fi, the password hash) live only in your ignored `installer/autoinstall.env` and on the stick.

## Checks

The `Makefile` is the one copy of the checks; CI runs the same targets. Install the linters at CI's versions with `pip install -r .github/lint/requirements.txt`.

| Target | Checks |
|---|---|
| `make lint` | All of the below but the VM |
| `make lint-shell` | ShellCheck on every script |
| `make lint-yaml`, `make lint-ansible` | yamllint; ansible-lint and a playbook syntax check |
| `make lint-nix` | `nix flake check` (builds the home configuration) and nixfmt; `make fmt-nix` formats |
| `make vm`, `make vm-config` | The VM test, or re-apply `config/` to the existing test VM |

## Routine

- **Apply** after a release, and every week or two for updates: read the [Arch news](https://archlinux.org/news/) since last time, then `sudo /opt/llangvilla/config/apply.sh`. Reboot when it says the kernel was upgraded.
- **Undo a bad upgrade** soon: only the newest 3 snapshots are kept ([config: Snapshots](config/README.md#snapshots)).
- **Firmware**: when Discover's tray icon says so, install in Discover (or `sudo fwupdmgr update`), then reboot.
- **Failing disk** (`plasma-disks` warns, or I/O errors): back up first ([#20](https://github.com/cqkh42/llangvilla/issues/20)), replace the disk, reinstall.
- **Failed first boot** (errors on the console, no reboot, stock Plasma at login): `journalctl -u llangvilla-firstboot.service -b`, fix, reboot to retry.
- **Refresh the stick** every few months: `installer/build-usb.sh --rebuild installer/autoinstall.env /dev/sdX`.

## Releases

`main` is what the machine runs: `/opt/llangvilla` is a clone of it, and `apply.sh` pulls it. Every commit on `main` is a release. Work goes to `develop`; a release merges `develop` into `main`.

| Branch | Takes | Merge method | Required checks |
|---|---|---|---|
| `develop` | A PR from a work branch (or Dependabot) | Squash | Lint: `shellcheck`, `config`, `home` |
| `main` | A PR from `develop` only | Merge commit | Lint, and `vm-install` (the VM test, about 20 minutes) |

Neither branch takes a direct push or a force push, and nobody can bypass the checks.

1. **Work:** branch from `develop`, open a PR into `develop`, squash-merge it once lint is green. To try the VM test on a branch early, start **VM install test** from the Actions tab on it.
2. **Release:** open a PR from `develop` into `main` (Pull requests → New, base `main`, compare `develop`). The VM test runs on it, whatever changed. Merge it with **Create a merge commit** once it is green, never squash: a squash gives `main` a commit `develop` doesn't have, and the next release conflicts.
3. **Apply** on the machine: `sudo /opt/llangvilla/config/apply.sh` ([Routine](#routine)).

A fix is a release too: it goes into `develop` and then to `main`, with the VM test. Nothing goes into `main` from any other branch, so `main` never needs merging back into `develop`. If the VM test fails because of Arch rather than the release, fix the test or the config on `develop` first; there is no way round it.

The branch rules are two rulesets (Settings → Rules) and the merge methods are allowed under Settings → General; neither is in the repo.

## Dependency bumps

| Dependency | Bumped by | Merged |
|---|---|---|
| GitHub Actions | Dependabot, weekly (Sundays), into `develop` | Automatically, once lint passes |
| The linters (`.github/lint/requirements.txt`) | Dependabot, weekly, into `develop` | Automatically, once lint passes |
| nixpkgs, home-manager, plasma-manager (`config/home/flake.lock`) | Dependabot, weekly, into `develop` | Automatically, once lint passes; the VM test checks it in the next release |
| Colloid themes (`config/ansible/roles/theme/defaults/main.yml`) | The upstream check opens an issue with the new commit, weekly | **By hand**: paste the commit, open a PR into `develop` |
| Phinger cursors (`config/ansible/roles/theme/defaults/main.yml`) | The upstream check opens an issue with the new tag and its archive's SHA-256, weekly | **By hand**: paste both, open a PR into `develop` |
| Arch packages, the ISO's `archlinux` image | Not pinned (rolling) | A release's VM test catches breakage; snapshots are the undo |

Dependabot is configured in `.github/dependabot.yml`, the merging in `.github/workflows/dependabot-automerge.yml` (it turns on GitHub's auto-merge, which waits for the required checks), the upstream check in `.github/workflows/upstream-check.yml` (run it by hand from the Actions tab).

When the VM test fails with nothing changed here, Arch changed something: read the log, reproduce with `make vm`, and often just wait a few days.

## Reinstalling

Everything but `/home` comes back from the repo. **Back up `/home` by hand first**: the installer wipes the disk, and there are no automatic backups yet ([#20](https://github.com/cqkh42/llangvilla/issues/20)).

1. Run the VM test on `main` (Actions → **VM install test**): Arch may have broken the installer since the last release.
2. Build a stick and boot it ([installer](installer/README.md)). It installs, powers off, and on the next boot applies the config and reboots once.
3. Restore `/home` (without `~/.cache`), then `sudo /opt/llangvilla/config/apply.sh` so home-manager takes its files back.
4. Sign in to GitHub in the terminal that opens at login (`gh auth login`; it stops opening once you have): pushes fail until you do.
5. Check `systemctl --failed` is empty.
