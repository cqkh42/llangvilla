#!/usr/bin/env bash
# Is there anything newer upstream than what this repo pins, for the dependencies
# Dependabot can't watch (.github/dependabot.yml covers the rest)?
#   - Colloid-kde: new commits on main (it has no releases)
#   - Colloid GTK theme: a newer release tag
#   - Phinger cursors: a newer release, with its archive's SHA-256 (upstream
#     publishes none, so it is computed here)
#   - Panel Colorizer: a newer release tag
# It never changes a pin: it reports, with the lines to paste.
#
#   .github/scripts/upstream-check.sh            print what's newer (safe anywhere)
#   .github/scripts/upstream-check.sh --issues   open or update one issue per finding
#                                                (needs gh and GH_TOKEN; the weekly
#                                                upstream-check workflow runs this)
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
theme_defaults=$root/config/ansible/roles/theme/defaults/main.yml
widgets_defaults=$root/config/ansible/roles/plasma_widgets/defaults/main.yml
issues=0
[[ ${1:-} == --issues ]] && issues=1

var() { sed -n "s/^$1: *\([^ #]*\).*/\1/p" "${2:-$theme_defaults}"; }
newer_version() { [[ $1 != "$2" && $(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1) == "$2" ]]; }

# report TITLE BODY: print it, and with --issues open an issue or update the open one
# with the same title (so a weekly run never piles up duplicates).
report() {
  local title=$1 body=$2 num
  printf '\n== %s\n%s\n' "$title" "$body"
  (( issues )) || return 0
  body+=$'\n\n---\n_Opened by `.github/scripts/upstream-check.sh` (the weekly upstream-check workflow)._'
  num=$(gh api "repos/$GITHUB_REPOSITORY/issues?state=open&per_page=100" \
          --jq ".[] | select(.pull_request == null and .title == \"$title\") | .number" | head -n1)
  if [[ -n $num ]]; then
    gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/$num" -f body="$body" --jq '"Updated \(.html_url)"'
  else
    gh api "repos/$GITHUB_REPOSITORY/issues" -f title="$title" -f body="$body" --jq '"Opened \(.html_url)"'
  fi
}

# ---- Colloid-kde: compare the pin with the head of main
kde_repo=$(var theme_colloid_kde_repo) kde_pin=$(var theme_colloid_kde_version)
kde_head=$(git ls-remote "$kde_repo" refs/heads/main | cut -f1)
if [[ -n $kde_head && $kde_head != "$kde_pin" ]]; then
  report "Upstream: Colloid-kde has new commits" "Colloid-kde has no releases; its \`main\` has moved on from the pinned commit.

- Changes: $kde_repo/compare/$kde_pin...$kde_head
- To upgrade, set in \`config/ansible/roles/theme/defaults/main.yml\`:
  \`theme_colloid_kde_version: $kde_head\`
- Then run the VM test (\`vm/test-vm.sh\`, or the VM workflow on the branch) before merging."
fi

# ---- Colloid GTK theme: the newest release tag (dated, so they sort)
repo=$(var theme_colloid_gtk_repo) pin=$(var theme_colloid_gtk_version)
tags=$(git ls-remote --tags "$repo")
latest=$(sed -n 's|.*refs/tags/\([^^]*\)$|\1|p' <<<"$tags" | sort -V | tail -n1)
if [[ -n $latest ]]; then
  # An annotated tag's commit is on its peeled ^{} line.
  commit=$(awk -v t="refs/tags/$latest^{}" '$2 == t {print $1}' <<<"$tags")
  [[ -n $commit ]] || commit=$(awk -v t="refs/tags/$latest" '$2 == t {print $1}' <<<"$tags")
  if [[ $commit != "$pin" ]]; then
    report "Upstream: Colloid gtk has a new release" "A newer release tag than the pinned commit: **$latest**.

- Release: $repo/releases/tag/$latest (changes: $repo/compare/$pin...$commit)
- To upgrade, set in \`config/ansible/roles/theme/defaults/main.yml\`:
  \`theme_colloid_gtk_version: $commit   # tag $latest\`
- Then run the VM test before merging."
  fi
fi

# ---- Phinger cursors: the newest release tag (vX.Y), with its archive's SHA-256
repo=$(var theme_phinger_repo) pin=$(var theme_phinger_tag)
latest=$(git ls-remote --tags "$repo" | sed -n 's|.*refs/tags/\(v[0-9][^^]*\)$|\1|p' | sort -V | tail -n1)
if [[ -n $latest ]] && newer_version "${pin#v}" "${latest#v}"; then
  dir=$(mktemp -d)
  curl -fsSL -o "$dir/phinger.tar.bz2" "$repo/releases/download/$latest/phinger-cursors-variants.tar.bz2"
  sha=$(sha256sum "$dir/phinger.tar.bz2" | cut -d' ' -f1)
  rm -rf "$dir"
  report "Upstream: Phinger cursors $latest is out" "A newer release than the pinned $pin: $repo/releases/tag/$latest

Phinger publishes no checksums; this is the SHA-256 of the archive downloaded just now.

- To upgrade, set in \`config/ansible/roles/theme/defaults/main.yml\`:
  \`theme_phinger_tag: $latest\`
  \`theme_phinger_sha256: $sha\`
- Then run the VM test before merging."
fi

# ---- Panel Colorizer: the newest release tag (vX.Y.Z)
repo=$(var plasma_widgets_colorizer_repo "$widgets_defaults") pin=$(var plasma_widgets_colorizer_version "$widgets_defaults")
tags=$(git ls-remote --tags "$repo")
latest=$(sed -n 's|.*refs/tags/\(v[0-9][^^]*\)$|\1|p' <<<"$tags" | sort -V | tail -n1)
if [[ -n $latest ]]; then
  commit=$(awk -v t="refs/tags/$latest^{}" '$2 == t {print $1}' <<<"$tags")
  [[ -n $commit ]] || commit=$(awk -v t="refs/tags/$latest" '$2 == t {print $1}' <<<"$tags")
  if [[ $commit != "$pin" ]]; then
    report "Upstream: Panel Colorizer has a new release" "A newer release tag than the pinned commit: **$latest**.

- Release: $repo/releases/tag/$latest (changes: $repo/compare/$pin...$commit)
- To upgrade, set in \`config/ansible/roles/plasma_widgets/defaults/main.yml\`:
  \`plasma_widgets_colorizer_version: $commit   # tag $latest\`
- Its settings in \`config/home/modules/plasma.nix\` are merged over its defaults; check the changelog for renamed ones.
- Then run the VM test before merging."
  fi
fi

echo
echo "Done."
