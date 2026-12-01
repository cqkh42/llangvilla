# vm

Runs the installer and the config from the working tree in a QEMU VM with UEFI firmware. It only writes to `~/.cache/llangvilla/`. Commands, options and environment variables are in `vm/test-vm.sh --help`.

```bash
installer/build-usb.sh       # build the ISO once
vm/test-vm.sh                # install, check the base, apply the config
vm/test-vm.sh config         # re-apply config/ to the existing install: the quick loop
vm/test-vm.sh boot           # look at it in a window (user jack, password test)
```

Needs QEMU, OVMF, the stick-building tools ([installer: Requirements](../installer/README.md#requirements)) and write access to `/dev/kvm` (`sudo usermod -aG kvm "$USER"`, then log in again); without KVM an install takes hours.

## What it tests

1. **Install** from the real stick image, built by `build-usb.sh` from a test `autoinstall.env` (blank disk, no countdown, power off on failure, test password). The working tree's `install.sh` and `packages.txt` go on it, so installer changes need no ISO rebuild.
2. **First boot** runs the real hook on a snapshot of the working tree (untracked files included), served to the VM over HTTP, so nothing needs pushing.
3. **Base system**: `vm/checks/base.sh`, run over SSH.
4. **Config**: applies again and fails on any change, reboots, logs in through a test-only autologin, checks the desktop session, re-applies with it running.

Beyond that it checks a result only where a change once succeeded without landing (`check_past_bugs` in `test-vm.sh`). Add a check there only for a bug like that, not to restate what a task already guarantees.

It can't test Wi-Fi, the real firmware, the `YES` prompt, a pinned `TARGET_DISK`, the real GPU, audio or Bluetooth, or first boot's timing on a home connection ([#37](https://github.com/cqkh42/llangvilla/issues/37)).

## CI

`.github/workflows/vm-test.yml` runs `vm/test-vm.sh all` on every PR into `main` (a required check), every Monday on `main` to catch Arch breakage, and on demand on any branch (Actions → **VM install test**). It uploads the installer logs and screenshots.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `The installer left no status` | It's waiting at a prompt or didn't find the stick: re-run with `--gui` |
| `The second run changed things` | A task isn't idempotent; the changed tasks are listed |
| `An SSH command timed out` | A command on the VM hung, or the step needs `ssh_limit=SECONDS`. Look with `vm/test-vm.sh boot` (`ssh -p 2222 jack@127.0.0.1`) |
| `Could not serve the snapshot on port 8418` | Set `VM_GIT_PORT` |
