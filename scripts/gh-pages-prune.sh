#!/usr/bin/env bash
# ADR-003 R3: remove stale files from the root of a gh-pages checkout.
#
# Usage: scripts/gh-pages-prune.sh <gh-pages checkout> <list file> [--apply]
#
# Dry run by default: it validates the list, reports what would go, and changes nothing.
# With --apply it removes the listed files, commits, and pushes to the checkout's origin
# (a fast-forward; the caller supplies the credentials, in CI the pages-deploy deploy key).
#
# Guards, each of which refuses the whole run: an absolute path or a `..` segment, anything under
# dev/ or .git, and the pages the current site needs (index.html, 404.html, .nojekyll,
# sitemap.xml, search.json, llms.txt). A listed path that is already gone is reported, not an error,
# so a rerun is safe.
set -euo pipefail

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
  echo "usage: $0 <gh-pages checkout> <list file> [--apply]" >&2
  exit 2
fi
repo="$1"; list="$2"; apply=0
if [ "${3:-}" = "--apply" ]; then apply=1; elif [ -n "${3:-}" ]; then echo "unknown argument: $3" >&2; exit 2; fi

[ -d "$repo/.git" ] || { echo "not a git checkout: $repo" >&2; exit 2; }
[ -f "$list" ] || { echo "no list file: $list" >&2; exit 2; }
branch="$(git -C "$repo" branch --show-current)"
[ "$branch" = "gh-pages" ] || { echo "refusing: checkout is on '$branch', not gh-pages" >&2; exit 2; }

protected='^(index\.html|404\.html|\.nojekyll|sitemap\.xml|search\.json|llms\.txt)$'
paths=(); bad=0
while IFS= read -r line || [ -n "$line" ]; do
  case "$line" in ''|'#'*) continue ;; esac
  p="$line"
  if [[ "$p" == /* ]]; then echo "refused (absolute path): $p" >&2; bad=1; continue; fi
  if [[ "$p" == ".." || "$p" == ../* || "$p" == */../* || "$p" == */.. ]]; then echo "refused (.. segment): $p" >&2; bad=1; continue; fi
  if [[ "$p" == dev || "$p" == dev/* ]]; then echo "refused (under dev/): $p" >&2; bad=1; continue; fi
  if [[ "$p" == .git || "$p" == .git/* ]]; then echo "refused (.git): $p" >&2; bad=1; continue; fi
  if [[ "$p" =~ $protected ]]; then echo "refused (protected page): $p" >&2; bad=1; continue; fi
  paths+=("$p")
done < "$list"
[ "$bad" -eq 0 ] || { echo "no files removed: the list failed validation" >&2; exit 1; }

present=(); missing=0
for p in "${paths[@]}"; do
  if git -C "$repo" ls-files --error-unmatch -- "$p" >/dev/null 2>&1; then present+=("$p"); else missing=$((missing + 1)); fi
done
echo "list: ${#paths[@]} paths; tracked on gh-pages: ${#present[@]}; already gone: $missing"
if [ "${#present[@]}" -gt 0 ]; then
  printf '%s\n' "${present[@]}" | awk -F/ '{ top = (NF == 1) ? "(root files)" : $1 "/"; n[top]++ } END { for (k in n) printf "  %-14s %5d\n", k, n[k] }' | sort
fi

if [ "$apply" -eq 0 ]; then
  echo "dry run: nothing changed (pass --apply to remove ${#present[@]} files)"
  exit 0
fi
if [ "${#present[@]}" -eq 0 ]; then echo "nothing to remove"; exit 0; fi

printf '%s\n' "${present[@]}" | git -C "$repo" rm -q --pathspec-from-file=-
git -C "$repo" -c user.name="gh-pages-prune" -c user.email="gh-pages-prune@users.noreply.github.com" \
  commit -q -m "Remove ${#present[@]} stale pages (ADR-003 R3)

Extension reference pages, research reports and specs, old articles and unused
dependency copies are not part of the core-only site."
git -C "$repo" push origin gh-pages
echo "removed ${#present[@]} files and pushed"
