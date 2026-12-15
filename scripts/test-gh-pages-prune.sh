#!/usr/bin/env bash
# Test scripts/gh-pages-prune.sh on a throwaway gh-pages fixture and a local bare remote.
# Every guard has a planted-defect case that must refuse and remove nothing.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
prune="$here/gh-pages-prune.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
fail=0
ok()   { echo "ok   - $1"; }
bad()  { echo "FAIL - $1"; fail=1; }

git init -q --bare "$tmp/remote.git"
git init -q -b gh-pages "$tmp/ghp"
git -C "$tmp/ghp" remote add origin "$tmp/remote.git"
mkdir -p "$tmp/ghp/reference" "$tmp/ghp/reports" "$tmp/ghp/dev/reference" "$tmp/ghp/deps"
for f in index.html 404.html .nojekyll sitemap.xml search.json llms.txt reference/pmed.html reference/sobol_pmed.html \
         reports/R1.md reports/R2.md deps/old.js dev/index.html dev/reference/sobol_pmed.html CLAUDE.html; do
  echo "$f" > "$tmp/ghp/$f"
done
git -C "$tmp/ghp" add -A
git -C "$tmp/ghp" -c user.name=t -c user.email=t@t commit -q -m seed
git -C "$tmp/ghp" push -q origin gh-pages
count() { git -C "$tmp/ghp" ls-files | wc -l | tr -d ' '; }
start="$(count)"

cat > "$tmp/good.txt" <<'EOF'
# comment line
reference/sobol_pmed.html
reports/R1.md
reports/R2.md
deps/old.js
CLAUDE.html
reports/already-gone.md
EOF

# 1. dry run changes nothing and reports the right counts
out="$("$prune" "$tmp/ghp" "$tmp/good.txt" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$(count)" = "$start" ] && grep -q 'tracked on gh-pages: 5' <<< "$out" && grep -q 'already gone: 1' <<< "$out"; then
  ok "dry run reports 5 present, 1 gone, and changes nothing"
else
  bad "dry run"
fi

# 2. planted defects: each must refuse, exit nonzero, and remove nothing
defect() {
  printf '%s\n' "reports/R1.md" "$2" > "$tmp/d.txt"
  "$prune" "$tmp/ghp" "$tmp/d.txt" --apply >/dev/null 2>&1; rc=$?
  if [ "$rc" -ne 0 ] && [ "$(count)" = "$start" ]; then ok "refuses $1"; else bad "refuses $1 (exit $rc, files $(count) of $start)"; fi
}
defect "a path under dev/" "dev/reference/sobol_pmed.html"
defect "dev itself" "dev"
defect "an absolute path" "/etc/passwd"
defect "a .. segment" "reference/../../x"
defect "a leading .." "../x"
defect "the home page" "index.html"
defect "404.html" "404.html"
defect ".nojekyll" ".nojekyll"
defect "sitemap.xml" "sitemap.xml"
defect "search.json" "search.json"
defect "llms.txt" "llms.txt"
defect ".git" ".git/config"

# 3. wrong branch is refused
git -C "$tmp/ghp" checkout -q -b other
if "$prune" "$tmp/ghp" "$tmp/good.txt" --apply >/dev/null 2>&1; then
  bad "refuses a checkout that is not on gh-pages"
else
  ok "refuses a checkout that is not on gh-pages"
fi
git -C "$tmp/ghp" checkout -q gh-pages

# 4. apply removes exactly the listed files, keeps everything else, and pushes a fast-forward
"$prune" "$tmp/ghp" "$tmp/good.txt" --apply >/dev/null 2>&1; rc=$?
kept_ok=1
for f in index.html 404.html .nojekyll sitemap.xml search.json llms.txt reference/pmed.html dev/index.html dev/reference/sobol_pmed.html; do
  [ -f "$tmp/ghp/$f" ] || kept_ok=0
done
gone_ok=1
for f in reference/sobol_pmed.html reports/R1.md reports/R2.md deps/old.js CLAUDE.html; do [ ! -e "$tmp/ghp/$f" ] || gone_ok=0; done
remote_ok=0
[ "$(git -C "$tmp/remote.git" rev-parse gh-pages)" = "$(git -C "$tmp/ghp" rev-parse gh-pages)" ] && remote_ok=1
if [ "$rc" -eq 0 ] && [ "$kept_ok" = 1 ] && [ "$gone_ok" = 1 ] && [ "$remote_ok" = 1 ] && [ "$(count)" = "$((start - 5))" ]; then
  ok "apply removed exactly 5 files, kept the rest and dev/, and pushed"
else
  bad "apply (rc $rc kept $kept_ok gone $gone_ok remote $remote_ok)"
fi

# 5. a rerun is safe
if "$prune" "$tmp/ghp" "$tmp/good.txt" --apply >/dev/null 2>&1 && [ "$(count)" = "$((start - 5))" ]; then
  ok "a rerun removes nothing more"
else
  bad "rerun"
fi

if [ "$fail" -eq 0 ]; then echo "all tests passed"; else echo "SOME TESTS FAILED"; exit 1; fi
