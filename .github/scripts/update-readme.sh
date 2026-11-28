#!/usr/bin/env bash
# Keep the Packages table in README.md in step with pkgs/: one row per pkgs/<name>/,
# sorted by name. Rows already in the table keep their hand-written description, a
# new package gets its PKGBUILD's pkgdesc, and rows of removed packages are dropped.
# The table lives between the two marker lines below. Run from anywhere:
#   .github/scripts/update-readme.sh
set -euo pipefail
cd "$(dirname "$0")/../.."

readme=README.md
start='<!-- packages:start -->'
end='<!-- packages:end -->'
if ! grep -qxF "$start" "$readme" || ! grep -qxF "$end" "$readme"; then
  echo "$readme lacks the '$start' / '$end' lines around the Packages table" >&2
  exit 1
fi

# rows already in the table, by package name
declare -A rows
while IFS= read -r line; do
  if [[ $line =~ ^\|\ \[([^]]+)\]\(pkgs/ ]]; then
    rows[${BASH_REMATCH[1]}]=$line
  fi
done < <(awk -v s="$start" -v e="$end" '$0 == s {on=1; next} $0 == e {on=0} on' "$readme")

table=$(mktemp)
trap 'rm -f "$table" "$readme.new"' EXIT
{
  echo
  echo '| Package | Description |'
  echo '|---------|-------------|'
  for dir in pkgs/*/; do
    [ -f "$dir/PKGBUILD" ] || continue
    name=$(basename "$dir")
    if [ -n "${rows[$name]:-}" ]; then
      echo "${rows[$name]}"
    else
      desc=$(cd "$dir" && set +eu && source ./PKGBUILD >/dev/null 2>&1; printf '%s' "${pkgdesc:-}")
      echo "| [$name](pkgs/$name) | ${desc//|/\\|} |"
      echo "Added $name to $readme" >&2
    fi
  done
  echo
} > "$table"

awk -v s="$start" -v e="$end" -v t="$table" '
  $0 == s { print; while ((getline l < t) > 0) print l; skip = 1; next }
  $0 == e { skip = 0 }
  !skip' "$readme" > "$readme.new"

if cmp -s "$readme" "$readme.new"; then
  echo "$readme: Packages table up to date" >&2
else
  mv "$readme.new" "$readme"
fi
