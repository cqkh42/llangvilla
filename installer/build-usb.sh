#!/usr/bin/env bash
# Builds the zero-touch install stick (installer/README.md, "Building the stick").
#
#   installer/build-usb.sh [--rebuild]                     build the ISO only
#   installer/build-usb.sh [--rebuild] ENV_FILE            ... and the stick image
#   installer/build-usb.sh [--rebuild] ENV_FILE /dev/sdX   ... and write it: ERASES the disk
#
# The ISO is the Arch live system with install.sh baked in (build.sh, run in an Arch
# Docker container). It is cached and rebuilt only when build.sh or install.sh
# changes, or with --rebuild; ISO=FILE uses that ISO instead (vm/test-vm.sh does).
#
# The stick is one FAT32 partition holding the ISO's files, which boot as they are
# on UEFI, and arch-autoinstall/ with ENV_FILE (checked first) and packages.txt.
# The image is built without root at ~/.cache/llangvilla/stick.img, then written
# with dd and deleted, as it holds ENV_FILE's secrets.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/llangvilla"
build_dir="$cache/iso-build"   # /work in the container
img="$cache/stick.img"
export MTOOLS_SKIP_CHECK=1     # mtools would object to the image's geometry

say() { printf '\n==> %s\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "${BASH_SOURCE[0]}"; }

rebuild=0
case "${1:-}" in
  -r|--rebuild) rebuild=1; shift ;;
  -h|--help) usage; exit 0 ;;
esac
(( $# <= 2 )) || { usage; exit 1; }
env_file=${1:-} disk=${2:-}

# ---------- checks first, before the long build
if [[ -n $env_file ]]; then
  bash "$here/install.sh" --check "$env_file" || die "Fix $env_file first."
fi
if [[ -n $disk ]]; then
  [[ -b $disk && $(lsblk -dnro TYPE "$disk") == disk ]] || die "$disk is not a whole disk (e.g. /dev/sdb, not /dev/sdb1)"
  [[ $(lsblk -dnro TRAN "$disk") == usb ]] || die "$disk is not attached over USB, refusing"
  if lsblk -nro MOUNTPOINT "$disk" | grep -qx /; then die "$disk holds the running system, refusing"; fi
fi

# ---------- the ISO
# shellcheck disable=SC2012  # our own fixed-pattern file names
newest_iso() { ls -1t "$build_dir"/out/arch-autoinstall-*.iso 2>/dev/null | head -n1 || true; }
if [[ -z ${ISO:-} ]]; then
  mkdir -p "$build_dir/out"
  cp "$here/build.sh" "$here/install.sh" "$build_dir/"
  hash=$(cat "$build_dir/build.sh" "$build_dir/install.sh" | sha256sum | cut -d' ' -f1)
  ISO=$(newest_iso)
  if (( rebuild )) || [[ -z $ISO || $(cat "$build_dir/out/.sources.sha256" 2>/dev/null) != "$hash" ]]; then
    say "Building the ISO in an archlinux:latest container (5-15 minutes)"
    docker=(docker)
    docker info >/dev/null 2>&1 || docker=(sudo docker)
    rm -f "$build_dir"/out/arch-autoinstall-*.iso
    # mkarchiso needs root in the container; hand the output back to us afterwards.
    "${docker[@]}" run --rm --privileged --pull=always -v "$build_dir":/work archlinux:latest \
      bash -c "bash /work/build.sh && chown -R $(id -u):$(id -g) /work/out" \
      || die "The ISO build failed; the output above says why. Re-run to retry."
    ISO=$(newest_iso)
    [[ -n $ISO ]] || die "The build finished but left no ISO in $build_dir/out"
    echo "$hash" > "$build_dir/out/.sources.sha256"
  fi
fi
[[ -f $ISO ]] || die "No ISO at $ISO"
say "ISO: $ISO"
[[ -n $env_file ]] || exit 0

# ---------- the stick image: one bootable FAT32 partition, built without root
say "Building the stick image"
umask 077
mkdir -p "$cache"
size_mb=$(( $(stat -c %s "$ISO") / 1024 / 1024 + 256 ))
rm -f "$img"
truncate -s "${size_mb}M" "$img"
echo 'start=1MiB, type=c, bootable' | sfdisk -q --label dos "$img"   # FAT32, at 1 MiB
mkfs.fat -F 32 -n AUTOINSTALL --offset 2048 "$img" $(( (size_mb - 1) * 1024 )) >/dev/null
files=$(mktemp -d "$cache/.iso.XXXXXX")
trap 'chmod -R u+w "$files"; rm -rf "$files"' EXIT
bsdtar -x -f "$ISO" -C "$files"
chmod -R u+w "$files"   # the ISO's files are read-only
mcopy -s -i "$img@@1M" "$files"/* ::/
mmd -i "$img@@1M" ::/arch-autoinstall
mcopy -i "$img@@1M" "$env_file" ::/arch-autoinstall/autoinstall.env
mcopy -i "$img@@1M" "$here/packages.txt" ::/arch-autoinstall/packages.txt
say "Stick image: $img"
[[ -n $disk ]] || exit 0

# ---------- write it
lsblk -p -o NAME,SIZE,MODEL,FSTYPE,LABEL,MOUNTPOINT "$disk" >&2
printf '\nEverything on %s will be erased. Type its path to continue: ' "$disk" >&2
read -r answer </dev/tty || die "No terminal to confirm on"
[[ $answer == "$disk" ]] || die "Input did not match, nothing was changed"
lsblk -nrpo NAME,MOUNTPOINT "$disk" | awk 'NF >= 2 {print $1}' | xargs -r sudo umount
sudo wipefs -qa "$disk"
sudo dd if="$img" of="$disk" bs=4M conv=fsync status=progress
rm -f "$img"
say "Done: remove the stick and boot the machine from it (installer/README.md, Installing)"
