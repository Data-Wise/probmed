#!/usr/bin/env bash
# Builds the Release and Dev sites from one source tree, each in its own copy, the way the
# pkgdown workflow does (ADR-004 G9). The copies matter: the Dev flavor rewrites sources in
# place, so building both in one checkout would test the wrong wording.
#
#   [FLAVORS="release dev"] scripts/build-flavor-sites.sh <source root> <output dir>
#
# Writes <output dir>/release (the site root) and <output dir>/dev (named dev, because
# scripts/check-site-links.R infers the Dev base URL from that name). Skips
# add-cran-badge.R: it reads the CRAN index over the network.
set -euo pipefail

src=$(cd "${1:?usage: build-flavor-sites.sh <source root> <output dir>}" && pwd)
mkdir -p "${2:?usage: build-flavor-sites.sh <source root> <output dir>}"
out=$(cd "$2" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

flavors=${FLAVORS:-"release dev"}
for flavor in $flavors; do
  dir="$work/$flavor"
  mkdir -p "$dir"
  rsync -a --exclude .git --exclude 'docs/dev' "$src"/ "$dir"/
  (
    cd "$dir"
    rm -f CLAUDE.md AGENTS.md
    Rscript scripts/prepare-site-flavor.R "$flavor" .
    Rscript -e 'pkgdown::build_site_github_pages(new_process = FALSE, install = FALSE)'
  )
done

for flavor in $flavors; do
  if [ "$flavor" = release ]; then
    # pkgdown writes a development version (a fourth component) to docs/dev, so a release
    # build with no root page means the tree is not releasable.
    test -f "$work/release/docs/index.html" || {
      echo "release build wrote no docs/index.html: the version is a development version" >&2
      exit 1
    }
    rm -rf "$out/release"
    cp -R "$work/release/docs" "$out/release"
    # A release build must not carry a development tree (the deploy step moves it away).
    rm -rf "$out/release/dev"
  else
    rm -rf "$out/dev"
    cp -R "$work/dev/docs/dev" "$out/dev"
  fi
done
echo "Built $flavors in $out"
