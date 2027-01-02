#!/usr/bin/env sh
#
# Read the brokers' newest trades, measure a period and keep the result.
# Every rule lives in mcp-invest-knowledge's trade-performance; this only calls it.
#
#   analyse.sh 2026-01-01 2026-12-31 "memo"
#   SKIP_FETCH=1 analyse.sh ...     measure the stored fills again, asking no broker
#
# Without amounts, the report also goes to derived/trade-performance/<from>_<to>.md.
set -eu

[ $# -ge 2 ] || { echo "usage: analyse.sh <from> <to> [memo]" >&2; exit 64; }
FROM="$1"; TO="$2"; NOTE="${3:-}"
IK="${REVIEW_IK:-$HOME/dev/me/mcp-invest-knowledge}"
STORE="${TRADE_PERFORMANCE_DIR:-$HOME/.local/share/trade-performance}"
HERE="$(cd "$(dirname "$0")" && pwd)"
BIN="$(mktemp -d)"
trap 'rm -rf "$BIN"' EXIT

( cd "$IK" && go build -o "$BIN/tp" ./cmd/trade-performance )
[ -n "${SKIP_FETCH:-}" ] || python3 "$HERE/fetch_moomoo.py"
# A broker is read when its exports are there. Its folder name is its importer's name.
for d in "$STORE"/raw/*/; do
  [ -d "$d" ] || continue
  "$BIN/tp" import -broker "$(basename "$d")" "$d"*
done
mkdir -p "$IK/derived/trade-performance"
"$BIN/tp" run -from "$FROM" -to "$TO" -note "$NOTE" -public "$IK/derived/trade-performance/${FROM}_${TO}.md"
