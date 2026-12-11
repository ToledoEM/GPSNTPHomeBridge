#!/usr/bin/env bash
# Append this week's release download totals (one row per tag) to the stats CSV.
# Columns: week,date,tag,downloads,weekly_new
#   downloads  = cumulative total of all assets attached to the tag
#   weekly_new = downloads minus the previous row for the same tag
# Re-running in the same ISO week replaces that week's rows instead of duplicating them.
set -euo pipefail

REPO="${GITHUB_REPOSITORY:-ToledoEM/GPSNTPHomeBridge}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${1:-$REPO_ROOT/.github/stats/downloads.csv}"
WEEK="${WEEK:-$(date -u +%G-W%V)}"
DATE="${DATE:-$(date -u +%Y-%m-%d)}"
HEADER="week,date,tag,downloads,weekly_new"

mkdir -p "$(dirname "$OUT")"

current="$(gh api --paginate "repos/$REPO/releases" \
    --jq '.[] | select(.assets | length > 0) | [.tag_name, (.assets | map(.download_count) | add)] | @csv' \
    | tr -d '"')"

if [ -z "$current" ]; then
    echo "no release download counts collected, refusing to write" >&2
    exit 1
fi

# Previous rows, minus any already written for this week.
previous=""
if [ -f "$OUT" ]; then
    previous="$(tail -n +2 "$OUT" | awk -F, -v w="$WEEK" '$1 != w')"
fi

new_rows="$(awk -F, -v w="$WEEK" -v d="$DATE" '
    NR == FNR { if ($0 != "") last[$3] = $4; next }
    {
        prev = ($1 in last) ? last[$1] : 0
        printf "%s,%s,%s,%d,%d\n", w, d, $1, $2, $2 - prev
    }
' <(printf '%s\n' "$previous") <(printf '%s\n' "$current"))"

{
    echo "$HEADER"
    printf '%s\n%s\n' "$previous" "$new_rows" | awk 'NF' | sort -t, -k1,1 -k3,3
} > "$OUT"

echo "wrote $(printf '%s\n' "$new_rows" | wc -l | tr -d ' ') rows for $WEEK to $OUT"
