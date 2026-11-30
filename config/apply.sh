#!/usr/bin/env bash
# config/apply.sh - personalise this machine from this repo (part 2, config/README.md).
# The one entrypoint for the config: the installer's first-boot hook runs it once,
# and you re-run it whenever the config changes. Safe to run again and again.
#
# Usage (as root):
#   sudo /opt/llangvilla/config/apply.sh             pull, upgrade the system, then apply
#   sudo config/apply.sh --no-pull                   apply the files as they are
#   sudo config/apply.sh -- --tags user_avatar       run one role (each role has its own tag);
#                                                    args after -- go to ansible-playbook
#
# Every run takes a snapshot of / (the newest 3 are kept), then a full `pacman -Syu`:
# on Arch, installing packages against a stale database is a partial upgrade
# (config/README.md). Read https://archlinux.org/news/ first: some posts need a manual step.
#
# Must not reboot or restart the display manager: at first boot it runs before the
# login screen (config/README.md, "Writing tasks").
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(dirname "$here")

say()  { printf '\033[1;36m[apply]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[apply] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "${BASH_SOURCE[0]}"; }

pull=1 playbook_args=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --no-pull) pull=0 ;;
    --) shift; playbook_args=("$@"); break ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "Unknown argument: $1" ;;
  esac
  shift
done

[[ $EUID -eq 0 ]] || die "Run as root (sudo $0)."

# One run at a time (first boot and a manual run must not overlap). The lock is on
# fd 9, which the re-run after `git pull` inherits, so it only takes the lock once.
if [[ ${LLANGVILLA_APPLY_LOCKED:-} != 1 ]]; then
  exec 9>/run/llangvilla-apply.lock
  flock -n 9 || die "Another apply.sh is already running."
  export LLANGVILLA_APPLY_LOCKED=1

  # Everything from here on also goes to a log file (the re-run inherits it). Keeps
  # the newest 20.
  log_dir=/var/log/llangvilla
  mkdir -p "$log_dir"
  log="$log_dir/apply-$(date +%Y%m%d-%H%M%S).log"
  : > "$log"   # exists before the cleanup below counts the files
  exec > >(exec 9>&-; tee -a "$log") 2>&1   # tee must not hold the lock
  say "Logging to $log"
  # shellcheck disable=SC2012  # our own fixed-pattern filenames
  ls -1t "$log_dir"/apply-*.log | tail -n +21 | xargs -r rm -f
fi

# 1. Update the checkout, then re-run the (possibly new) copy of this script.
if (( pull )); then
  if git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then
    say "Pulling $repo..."
    git -c safe.directory="$repo" -C "$repo" pull --ff-only \
      || die "git pull failed (local changes or a diverged branch in $repo?). Use --no-pull to apply as is."
    exec bash "$here/apply.sh" --no-pull -- "${playbook_args[@]}"
  fi
  say "$repo is not a git checkout, applying it as it is."
fi

# 2. A pacman lock left by a run killed mid-transaction (power cut) would fail every
# later run. Safe to remove when no pacman is running: this run holds the apply lock.
if [[ -e /var/lib/pacman/db.lck ]] && ! pgrep -x pacman >/dev/null; then
  say "Removing a stale pacman lock (no pacman is running)."
  rm -f /var/lib/pacman/db.lck
fi

# 3. A read-only snapshot of / as /.snapshots/before-upgrade-<time>, keeping the newest
# 3: the undo for a bad Arch upgrade, which re-applying can't fix (config/README.md,
# "Snapshots"). Covers / only: /home, logs and the package cache are separate subvolumes.
if [[ $(findmnt -no FSTYPE /) == btrfs ]] && btrfs subvolume show /.snapshots >/dev/null 2>&1; then
  snap=/.snapshots/before-upgrade-$(date +%Y%m%d-%H%M%S)
  btrfs subvolume snapshot -r / "$snap" >/dev/null || die "Could not snapshot / to $snap, so not upgrading."
  say "Snapshot of / before the upgrade: $snap"
  # The timestamps sort oldest first; all but the newest 3 go.
  printf '%s\n' /.snapshots/before-upgrade-* | head -n -3 | while read -r old; do
    btrfs subvolume delete "$old" >/dev/null && say "Deleted the old snapshot $old"
  done
else
  say "No snapshot before the upgrade: / is not btrfs, or /.snapshots is not a subvolume."
fi

# 4. Upgrade everything, so the playbook installs against a current package database,
# and install ansible (the installer only guarantees git and a base).
say "Upgrading the system (pacman -Syu)..."
pacman -Syu --needed --noconfirm ansible || die "System upgrade failed. Fix it with pacman, then run again."
[[ -d /usr/lib/modules/$(uname -r) ]] \
  || say "Reboot when convenient: the running kernel was upgraded and its modules are gone."

# 5. Apply. The playbook ends with home-manager, the user layer (config/home).
say "Running the Ansible playbook..."
export ANSIBLE_CONFIG="$here/ansible/ansible.cfg"
cd "$here/ansible"
ansible-playbook site.yml "${playbook_args[@]}"
say "Done."
