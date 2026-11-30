# The one place the repo's checks are spelled out: CI (.github/workflows/lint.yml)
# and the docs run these targets. What each one checks: README.md, Development.
#
# The linters are pinned in .github/lint/requirements.txt:
#   pip install -r .github/lint/requirements.txt
# Nix comes from your system. SHELLCHECK=/path/to/shellcheck picks a ShellCheck.

SHELL := /bin/bash
.SHELLFLAGS := -euo pipefail -c
SHELLCHECK ?= shellcheck
# path: (not a git reference), so new, untracked files are part of the flake.
FLAKE := path:$(CURDIR)/config/home

.PHONY: lint lint-shell lint-yaml lint-ansible lint-nix lint-docs fmt-nix vm vm-config

lint: lint-shell lint-yaml lint-ansible lint-nix lint-docs

lint-shell:
	$(SHELLCHECK) installer/*.sh config/*.sh vm/*.sh vm/checks/*.sh .github/scripts/*.sh config/ansible/roles/*/files/*.sh

lint-yaml:
	yamllint .

lint-ansible:
	@# From the repo root, so .ansible-lint picks the files. Deprecation warnings off for
	@# ansible-lint only: it loads every callback plugin in ansible-core, and two of those
	@# are deprecated. The syntax check below keeps them, for the playbook's own.
	ANSIBLE_DEPRECATION_WARNINGS=False ansible-lint
	cd config/ansible && ANSIBLE_CONFIG=ansible.cfg ansible-playbook --syntax-check site.yml

lint-nix:
	nix flake check '$(FLAKE)'
	find config/home -name '*.nix' -print0 | xargs -0 nix run '$(FLAKE)#formatter.x86_64-linux' -- --check

lint-docs:
	.github/scripts/check-links.py

fmt-nix:
	find config/home -name '*.nix' -print0 | xargs -0 nix run '$(FLAKE)#formatter.x86_64-linux' --

vm:
	vm/test-vm.sh all

vm-config:
	vm/test-vm.sh config
