# installer

Zero-touch Arch Linux installer on a USB stick. Boot the stick and the machine installs itself and powers off, about 15–25 minutes later. The result is a clean base system: user, Wi-Fi, SSH, KDE Plasma, btrfs and systemd-boot. Its first boot hands over to the [config](../config/README.md).

> [!WARNING]
> The installer erases the target disk. A disk that already holds data is never erased without someone typing `YES` at the console. The stick holds your Wi-Fi password and a password hash, so keep it physically safe.

## Quick start

```bash
git clone https://github.com/cqkh42/llangvilla.git && cd llangvilla
cp installer/autoinstall.env.example installer/autoinstall.env   # git ignores it
nano installer/autoinstall.env                                   # fill in the placeholders
lsblk -d -p -o NAME,SIZE,MODEL,TRAN --filter 'TRAN=="usb"'       # find the stick
installer/build-usb.sh installer/autoinstall.env /dev/sdX        # build ISO + stick
```

Then boot the target machine from the stick's UEFI entry with Secure Boot off ([Installing](#installing)).

## How it works

### Components

| File | Runs on | Purpose |
|---|---|---|
| `build-usb.sh` | Build computer | Builds the ISO in Docker, then the stick image, and writes it to the stick |
| `build.sh` | Docker container | Builds the ISO with `archiso` and bakes in `install.sh` |
| `install.sh` | Live ISO | Validates the config, partitions, runs `pacstrap`, configures the system, powers off |
| `packages.txt` | — | Base package list. Copied onto the stick, not baked into the ISO |
| `autoinstall.env.example` | — | Template for your `autoinstall.env` |

### Stick layout

One FAT32 partition, labelled `AUTOINSTALL`:

```
├── EFI/, loader/, arch/, boot/  the custom ISO's files, which boot as they are on UEFI
└── arch-autoinstall/
    ├── autoinstall.env          machine settings and secrets
    ├── packages.txt             from the repo
    ├── install.sh               optional; replaces the ISO's copy (used by vm/test-vm.sh)
    └── logs/                    install-*.log, last-status
```

### Install sequence

1. The firmware boots the live system from the stick, which runs `/root/install.sh`.
2. `install.sh` finds `arch-autoinstall/autoinstall.env` and validates it.
3. It connects to the network (cable, else Wi-Fi), syncs the clock and refreshes the keyring.
4. It resolves every package name against the repositories.
5. It selects the target disk and asks for confirmation.
6. It partitions the disk (GPT: 1 GiB ESP + root) and creates the btrfs subvolumes `@`, `@home`, `@log`, `@pkg` and `@.snapshots`.
7. `pacstrap` installs the packages.
8. It configures the system: fstab, locale, hostname, user, sudo, Wi-Fi, SSH, zram (with zswap off on the kernel command line), the first-boot hook and systemd-boot.
9. It copies the logs to the stick and powers off.

Nothing is written to the target disk before step 6. A bad setting, network problem or unknown package stops the install with the disk untouched.

## Requirements

| | Requirement |
|---|---|
| Build computer | Linux with Docker and internet access |
| USB stick | 2 GB or more (erased every time) |
| Target machine | UEFI, Secure Boot off, internal disk of 40 GB or more |

Build computer packages (QEMU, OVMF and OpenSSH are only for [`vm/`](../vm/README.md)):

```bash
# Arch
sudo pacman -S --needed docker libarchive mtools dosfstools util-linux qemu-desktop edk2-ovmf openssh openssl git
# Debian / Ubuntu
sudo apt install -y docker.io libarchive-tools mtools dosfstools fdisk qemu-system-x86 qemu-utils ovmf openssh-client openssl git

sudo systemctl enable --now docker
sudo usermod -aG kvm "$USER"        # log out and in again
```

Docker is used even on Arch so that every build gets a clean, current Arch with `archiso`.

## Building the stick

### 1. Fill in the settings

```bash
cp installer/autoinstall.env.example installer/autoinstall.env
nano installer/autoinstall.env
installer/install.sh --check installer/autoinstall.env
```

Git ignores `autoinstall.env`, so it can stay in your checkout for the next stick. You must set `WIFI_SSID`, `WIFI_PSK` (or `''` for both on a cabled machine) and `PASSWORD_HASH` (from `openssl passwd -6`). Everything else is fixed in `install.sh` ([configuration reference](#configuration-reference)). `--check` reports every problem at once; `build-usb.sh` and the installer run the same check.

The file is sourced by bash: use single quotes, and avoid `'` in the Wi-Fi password.

### 2. Build and write the stick

Run `lsblk -d -p -o NAME,SIZE,MODEL,TRAN --filter 'TRAN=="usb"'` with the stick unplugged and then plugged in; the new line is the stick. Check the size and model: the wrong disk will be erased.

```bash
installer/build-usb.sh installer/autoinstall.env /dev/sdX
```

It checks the settings, then refuses anything that isn't a whole USB disk, so it fails before the long build. Then it:

1. Builds the ISO in a privileged `archlinux:latest` container (5–15 minutes). The ISO is cached in `~/.cache/llangvilla/iso-build/out/` and reused until `build.sh` or `install.sh` changes; `--rebuild` forces a new one.
2. Builds the stick image without root: one FAT32 partition with the ISO's files and `arch-autoinstall/`.
3. Asks you to type the disk path, then erases the stick and writes the image with `dd`. The image is deleted afterwards, as it holds your secrets.

Without the disk it stops after the image (`~/.cache/llangvilla/stick.img`), and with no arguments after the ISO.

The ISO is only a live system plus `install.sh`. Packages come from the mirrors at install time, so an old ISO still installs a current system. To change a setting later, edit `autoinstall.env` on the stick (any computer mounts it), or re-run `build-usb.sh`.

## Installing

1. Plug in the stick, and an Ethernet cable if available.
2. In the firmware setup (`F2` on a Dell), set boot mode to **UEFI** and turn **Secure Boot off**.
3. Open the one-time boot menu (`F12`) and choose the stick's **UEFI** entry.
4. The installer prints its plan and the target disk.
5. Confirm:
   - **Blank disk:** a 30-second countdown runs; any key aborts.
   - **Disk with data:** the installer waits for `YES`; anything else aborts without erasing.
6. On `INSTALL COMPLETE` the machine powers off. Remove the stick.
7. Power on. The first boot runs the [first-boot hook](#first-boot-hook) (a few minutes of console output) and reboots once. The second boot reaches the login screen (Plasma Login Manager).

What a good install looks like is what `vm/test-vm.sh check` checks ([vm: Base system](../vm/README.md#base-system-check)).

## Configuration reference

### `autoinstall.env`

Your copy (`installer/autoinstall.env`, ignored by git) is copied onto the stick, in `arch-autoinstall/`. It holds only the secrets:

| Variable | Description |
|---|---|
| `WIFI_SSID` | Wi-Fi used by the installer when there is no cable, and configured on the system. `''` for cable only |
| `WIFI_PSK` | WPA2 passphrase, 8–63 characters (or 64 hex digits). WPA3-only and hidden networks are not supported |
| `PASSWORD_HASH` | Crypt hash from `openssl passwd -6` for the login user, never a plain password |

The machine's facts are fixed in a block at the top of `install.sh`: host name, timezone, locale, keymaps, user and full name, the repository for the [first-boot hook](#first-boot-hook), the target disk (`auto`: the largest internal non-USB disk of at least 40 GB), the 30-second countdown and what happens on failure (a root shell). The root account is always locked. `autoinstall.env` is sourced after that block, so a line in it overrides any of them, for example `TARGET_DISK=/dev/disk/by-id/nvme-…` to pin the disk. The VM test overrides `TARGET_DISK`, `CONFIRM_SECONDS`, `ON_FAILURE` and `CONFIG_REPO_URL` this way ([vm: Test stick](../vm/README.md#test-stick-install)).

### `packages.txt`

The base package list, one or more names per line, with `#` comments. `build-usb.sh` copies it onto the stick, so changing it needs no ISO rebuild. Names are checked against the repositories before the disk is touched.

The installer always adds: `base`, `linux-firmware`, `mkinitcpio`, `sudo`, `networkmanager`, `openssh`, `zram-generator`, `linux` and `linux-lts` (with `linux` as the default boot entry), CPU microcode, `btrfs-progs` (btrfs root) and `git`. It enables `sshd`, and `plasmalogin` (the login screen) and `bluetooth` if they are installed.

Only add packages the machine needs to boot to a usable desktop on this hardware. Apps belong in the config, which applies without a reinstall ([what goes in the config](../config/README.md#what-goes-in-the-config)).

## First-boot hook

This is the only interface between the installer and the config. The installer:

- adds `git`;
- writes `/usr/local/lib/llangvilla/firstboot.sh`, which clones the repository to `/opt/llangvilla` (if not already cloned, retrying for about 5 minutes while the network comes up) and runs `config/apply.sh`. If either fails, it leaves a notice on the text console (`/etc/issue.d/`) and in the login message (`/etc/motd.d/`, shown over SSH) until a later run succeeds;
- writes and enables `llangvilla-firstboot.service`, plus `NetworkManager-wait-online.service` so that `network-online.target` waits for the network.

The unit runs before the login screen (`Before=display-manager.service plasmalogin.service`), with its output on the console and no time limit: stopping a run mid-upgrade could break the system. SSH and the text consoles (`Ctrl+Alt+F2`) work meanwhile. If it fails, the login screen starts anyway, with a notice on the console and in SSH logins, and the hook runs again on the next boot.

The unit only runs while `/var/lib/llangvilla/firstboot.done` is absent, and that marker is written only on success. The machine reboots once after success. The marker is written first, so the reboot cannot loop.

## Maintenance

| Change | Steps |
|---|---|
| Base packages | Edit `packages.txt`, run `vm/test-vm.sh`, commit, re-run `build-usb.sh` |
| Apps, theming, settings | Change `config/`, not the installer ([config](../config/README.md)) |
| Wi-Fi, password | Edit your `autoinstall.env`, re-run `build-usb.sh` (or edit the copy on the stick and run `install.sh --check` on it) |
| User, host name, locale, disk | Edit the block at the top of `install.sh`, commit, re-run `build-usb.sh` |
| Installer | Edit `install.sh`, run `vm/test-vm.sh`, commit, re-run `build-usb.sh` (rebuilds the ISO) |
| Live environment | `build-usb.sh --rebuild` every few months, for newer kernel and firmware on the ISO |

## Optional extras

### Snapshots

The `@.snapshots` subvolume is mounted at `/.snapshots`; the config fills it before every upgrade ([config: Snapshots](../config/README.md#snapshots), with the rollback steps). fstab has no `subvolid=`, so a rolled-back `@` still mounts.

### Nvidia graphics

The base uses the open-source drivers (nouveau). For the proprietary driver, add `nvidia-open` and `nvidia-utils` in the config and reboot.

## Troubleshooting

Every run, including failed ones, leaves `logs/install-*.log` and `logs/last-status` in `arch-autoinstall/` on the stick. On failure the installer stops at a root shell. Fix the problem there and run `/root/install.sh` again.

### Building

| Symptom | Cause and fix |
|---|---|
| ISO build fails | Usually a network or mirror hiccup; the last 30 lines of output say. Re-run |
| `is not attached over USB, refusing` | Wrong disk, or a card reader that isn't USB. Check with `lsblk` |

### Booting the stick

| Symptom | Cause and fix |
|---|---|
| Stick refused or a security warning | Secure Boot is on. Turn it off |
| Stick missing from the boot menu | Not booted in UEFI mode, an incomplete write or an unusual port. Check the firmware's boot mode, try another port, re-run `build-usb.sh` |
| Installed system boots back into the stick | Remove the stick, or put the internal disk first in the boot order |

### During the install

| Message | Cause and fix |
|---|---|
| `Could not find arch-autoinstall/autoinstall.env` | Run `lsblk -f`: the stick's partition is `AUTOINSTALL`. Check the folder on it is named `arch-autoinstall` |
| `autoinstall.env has problems` | Fix the listed settings |
| `Some packages … do not exist` | Typo or renamed package in `packages.txt`. The pacman error names it |
| `No wireless interface found` | Missing firmware or unsupported chip. Install over Ethernet |
| `No internet over Wi-Fi` | Wrong SSID or password, or quoting. WPA3-only networks are unsupported |
| `Could not refresh the Arch keyring` | Clock or mirror problem. Check `timedatectl`, then re-run |
| `No suitable target disk found` | Disk under 40 GB, behind a USB bridge, or a pinned `TARGET_DISK` does not exist. Check `ls -l /dev/disk/by-id/` |
| Prompt to type `YES` | The disk holds data. Type `YES` only to erase it; press Enter to abort |
| `pacstrap failed twice` | Mirror problem or package conflict (see the log). Re-run |
| `sgdisk`/`wipefs`: disk busy | Leftover LVM or RAID. Run `vgchange -an; mdadm --stop --scan`, then re-run |

### After the install

| Symptom | Cause and fix |
|---|---|
| No boot entry in the firmware menu | The fallback `\EFI\BOOT\BOOTX64.EFI` is used. Run `sudo bootctl install` |
| Wi-Fi not connected | `nmcli device wifi connect SSID password PASS`. Profile: `/etc/NetworkManager/system-connections/autoinstall-wifi.nmconnection` |
| SSH refused | Log in as the user (`jack`) with its password (root is locked and can't log in over SSH) |
| First-boot hook fails | `journalctl -u llangvilla-firstboot.service -b`. Clone errors are the hook's (network, URL, branch); later errors are the [config's](../config/README.md#troubleshooting) |
| First boot is slow | Expected: the config runs before the login screen, with no time limit. Don't power off. Watch it on the console, over SSH or on `Ctrl+Alt+F2` (`journalctl -fu llangvilla-firstboot.service`) |
| `First-boot configuration FAILED` on the console or at SSH login | See `/var/log/llangvilla/` and `journalctl -u llangvilla-firstboot.service -b`. Fix, then reboot to retry; the notice goes away after a successful run |

## Security

- The repository is public. The secrets (Wi-Fi SSID and passphrase, `PASSWORD_HASH`) exist only in your `autoinstall.env` and its copy on the stick. `build-usb.sh` deletes the stick image after writing it.

- `.gitignore` excludes `autoinstall.env`, `*.iso` and `*.qcow2`. A password hash can be cracked offline, so never commit one.
- SSH is on, with password login (Arch's stock `sshd` settings), so it is only as strong as the user's password: use a strong one you don't use elsewhere. Root can't log in over SSH. Only the LAN can reach it (behind the router's NAT), and the firewall rate-limits it.
- Arch has no firewall by default; the config adds one (ufw: incoming blocked, SSH rate-limited; [config](../config/README.md)).
- The VM tests use a throwaway password, kept in `~/.cache/llangvilla/vm/`.

## Limitations

- No disk encryption, Secure Boot signing or dual boot.
- The first-boot hook clones over HTTPS without credentials, so the repository must be public.
- One machine: its host name and user are fixed in `install.sh`.
- btrfs only: the config's snapshots before upgrades rely on it.
