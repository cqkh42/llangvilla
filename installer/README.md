# installer

A zero-touch Arch installer on a USB stick. Boot it and the machine installs a clean base system (user, Wi-Fi, SSH, Plasma, btrfs, systemd-boot, `linux` and `linux-lts`) and powers off, 15–25 minutes later. Its first boot hands over to the [config](../config/README.md).

> [!WARNING]
> It erases the target disk. A disk that holds data is only erased after someone types `YES` at the console. The stick holds your Wi-Fi password and a password hash: keep it safe.

| File | Does |
|---|---|
| `build-usb.sh` | Builds the ISO in Docker, then the stick image, and writes it to the stick |
| `build.sh` | Runs in the container: builds the ISO with `archiso`, with `install.sh` baked in |
| `install.sh` | Runs on the live system: checks the settings, partitions, `pacstrap`, configures, powers off. The machine's facts (host name, user, locale, disk, repo) are fixed at its top |
| `packages.txt` | The base packages: only what's needed to boot to a usable desktop. Copied onto the stick |
| `autoinstall.env.example` | Template for your `autoinstall.env` |

## Requirements

- A Linux build computer with Docker, plus `libarchive`, `mtools`, `dosfstools`, `util-linux`, `openssl`, `git` (and QEMU, OVMF, OpenSSH for `vm/`).
- A USB stick of 2 GB or more (erased every time).
- The target: UEFI, Secure Boot off, an internal disk of 40 GB or more.

## Building the stick

```bash
cp installer/autoinstall.env.example installer/autoinstall.env   # git ignores it
nano installer/autoinstall.env
installer/install.sh --check installer/autoinstall.env
lsblk -d -p -o NAME,SIZE,MODEL,TRAN --filter 'TRAN=="usb"'       # find the stick
installer/build-usb.sh installer/autoinstall.env /dev/sdX
```

`autoinstall.env` holds only the secrets: `WIFI_SSID` and `WIFI_PSK` (`''` for both on a cable; WPA2, not hidden) and `PASSWORD_HASH` (`openssl passwd -6`). It's sourced by bash after `install.sh`'s fixed block, so a line in it overrides any of those, e.g. `TARGET_DISK=/dev/disk/by-id/nvme-…`. Use single quotes.

`build-usb.sh` refuses anything that isn't a whole USB disk, builds the ISO (cached in `~/.cache/llangvilla/iso-build/out/` until `build.sh` or `install.sh` changes; `--rebuild` forces it), builds the image, asks you to type the disk path, and writes it with `dd`. Packages come from the mirrors at install time, so an old ISO still installs a current system.

## Installing

1. Plug in the stick, and a cable if there is one.
2. Firmware setup (`F2`): UEFI mode, Secure Boot off. Boot menu (`F12`): the stick's UEFI entry.
3. A blank disk gets a 30-second countdown (any key aborts); a disk with data waits for `YES`.
4. On `INSTALL COMPLETE` it powers off. Remove the stick and power on.
5. First boot runs the hook (console output for a while: it fetches Nix) and reboots once into the login screen.

Nothing touches the disk before partitioning, so a bad setting, network problem or unknown package stops with the disk untouched.

## First-boot hook

The one link to the config. `llangvilla-firstboot.service` runs before the login screen with no time limit (stopping it mid-upgrade could break the system). It clones the repo to `/opt/llangvilla`, retrying for about 5 minutes while the network comes up, and runs `config/apply.sh`. On success it writes `/var/lib/llangvilla/firstboot.done` and reboots once. On failure it leaves a notice on the console (`/etc/issue.d`) and at SSH login (`/etc/motd.d`), the login screen starts anyway, and it runs again on the next boot. SSH and `Ctrl+Alt+F2` work meanwhile: `journalctl -fu llangvilla-firstboot.service`.

## Troubleshooting

Every run leaves `logs/install-*.log` and `logs/last-status` in `arch-autoinstall/` on the stick. On failure it stops at a root shell: fix it and run `/root/install.sh` again. Its messages say what's wrong; the less obvious ones:

| Symptom | Fix |
|---|---|
| Stick refused, or missing from the boot menu | Secure Boot on, or not UEFI mode. Try another port, or rebuild the stick |
| `Could not find arch-autoinstall/autoinstall.env` | `lsblk -f`: the stick's partition is `AUTOINSTALL` |
| `No suitable target disk found` | Disk under 40 GB, behind USB, or a pinned `TARGET_DISK` that doesn't exist |
| `sgdisk`/`wipefs`: disk busy | Leftover LVM or RAID: `vgchange -an; mdadm --stop --scan`, re-run |
| Installed system boots back into the stick | Remove it, or put the internal disk first |
| No firmware boot entry | `sudo bootctl install` |
| Wi-Fi not connected | `nmcli device wifi connect SSID password PASS` |
| Proprietary Nvidia driver wanted | Add `nvidia-open` and `nvidia-utils` in the config |

SSH is on with password login for the user (root is locked), so use a strong password; the firewall rate-limits it. No disk encryption, Secure Boot signing or dual boot.
