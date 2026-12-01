# llangvilla

Home-network config for one machine: a Dell OptiPlex (inventory name `optiplex`) running **Arch Linux** with KDE Plasma; Arch is the only target. No app code or test suite: changes are shell scripts, YAML, Nix and docs.

## Scope

One home PC, one user, nothing exposed to the internet, and the config changes weekly at most. Size the work to that:

- Prefer the simplest thing that works, and prefer removing code to adding it. Every new script, workflow, check, option or doc section needs a stated reason why this machine needs it.
- Do what was asked. When asked for improvements ("anything else?"), give a short ranked list, say which you'd skip and why, and wait for a pick. If told "do all of it", name the ones you'd skip before starting.

## Where things are

The root `README.md` has the overview, the `make` targets, routine tasks, releases and dependency bumps; each part's README says how to use it. Don't repeat them here.

- `installer/` – part 1: the zero-touch installer (`build-usb.sh`, `build.sh`, `install.sh`, `packages.txt`, `autoinstall.env.example`).
- `config/` – part 2: `apply.sh`, the Ansible playbook (`config/ansible`), the home-manager flake (`config/home`, with `theme.json` for the look and `host.json` for the machine's facts, both read by Nix and Ansible).
- `vm/` – part 3: `test-vm.sh`, the QEMU test of both; `checks/base.sh` holds the base-system checks it runs on the VM.
- `docs/design.md` – what the machine should be.
- `.github/` – CI (lint on every push; the VM test on PRs into `main`, weekly and on demand), Dependabot, the upstream check.
- The to-do list is GitHub issues (no `TODO.md`).

The only link between parts 1 and 2 is the first-boot hook: the installer clones the repo to `/opt/llangvilla` and runs `config/apply.sh`. Keep it that way: the installer must not know about Ansible, and the config must not assume installer settings.

## Working here

- Branches: `main` is production (the machine pulls it); work goes to `develop`. Branch from `develop` and open PRs **into `develop`**, never `main`: a release is a `develop` → `main` PR the owner opens ([README: Releases](README.md#releases)). The VM test runs on the release, so push and let it run there, or start it by hand on a branch.
- Lint before pushing: `make lint` (or one target; the `Makefile` is the one copy of the commands, and CI calls the same targets). Install the linters at CI's versions with `pip install -r .github/lint/requirements.txt` (the full `ansible` package provides `community.general`, since Galaxy may be unreachable). Nix is preinstalled in the cloud container; `make lint-nix` uses a `path:` flake reference, so new, untracked files count.
- Don't run the playbook or `config/apply.sh` (`--syntax-check` is fine), `build-usb.sh` against a disk, or `install.sh` (except `--check`) here. They modify the host, and the installer wipes disks. `vm/test-vm.sh` only touches `~/.cache/llangvilla`, but a real install needs KVM and Arch mirrors, which the cloud container lacks: push and let the VM workflow run (on the release PR, or started by hand on the branch).
- Never commit real Wi-Fi credentials, password hashes or a filled-in `autoinstall.env`. Keep the placeholders.
- The config's first run is before login: never restart the display manager (`plasmalogin`) or reboot from it, and don't need a desktop session (`config/README.md`, Writing tasks).
- Removing something takes an explicit `state: absent` or `packages_remove` (`config/README.md`, Removing things).
- Scripts use `set -euo pipefail` (`install.sh` uses `-uo`, deliberately, so failures drop to a shell). Keep that style.
- No decision log: the code is the current decision. Where the reason for a choice isn't obvious and undoing it would break something, say so in a short comment beside it; the history is in git, PRs and issues. Don't cite issue or doc sections from code comments. Open questions go in issues.
- Keep the docs short: say how to use a part, not what its code already says.

## Sessions

- One topic per session. When a PR merges or the topic changes, suggest a fresh session and offer a handoff prompt to paste into it: the goal, the branch or PR, decisions made, what's left.
- Say so when a session has grown long (several PRs, hours of work, lots of big tool output). Every reply re-reads the whole history.
- Use subagents without being asked for broad read-only sweeps where only the summary matters (CI logs, past transcripts, whole-repo reviews) and for independent work that can run in parallel. Don't use them for small lookups: each one starts cold.
