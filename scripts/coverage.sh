#!/usr/bin/env bash
# Runs the test suite with coverage and reports total line coverage.
# Usage: coverage.sh [min-percentage]   (fails if coverage is below it)
set -euo pipefail

# Decimal separators must not depend on the caller's locale.
export LC_ALL=C

cd "$(dirname "$0")/.."

threshold="${1:-}"
if [[ -n "$threshold" && ! "$threshold" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
  echo "coverage.sh: threshold must be a number, got '$threshold'" >&2
  exit 2
fi

# LCOV_FILE reports an existing lcov file without running the suite. The script
# tests use it to check the exclusion and threshold maths on fixtures.
lcov="${LCOV_FILE:-coverage/lcov.info}"
if [[ -n "${LCOV_FILE:-}" ]]; then
  if [[ ! -f "$lcov" ]]; then
    echo "coverage.sh: LCOV_FILE does not exist: $lcov" >&2
    exit 2
  fi
else
  fvm flutter test --coverage
fi

# Generated files are not hand-written code and must not move the ratio.
# Keep four decimals so the threshold compares the raw percentage, not the
# rounded value shown to the user.
total=$(awk -F: '
  /^SF:/ {
    path = substr($0, 4)
    sub(/\r$/, "", path)
    gsub(/\\/, "/", path)
    skip = (path ~ /\.g\.dart$/ || path ~ /(^|\/)app_localizations[^\/]*\.dart$/ || path ~ /(^|\/)bootstrap\.config\.dart$/ || path ~ /(^|\/)canonical_species_data\.dart$/)
  }
  /^LF:/ { if (!skip) lines += $2 }
  /^LH:/ { if (!skip) hit   += $2 }
  END    { if (lines) printf "%.4f", hit * 100 / lines; else print "0" }
' "$lcov")

if [[ -n "$threshold" ]] && ! awk -v t="$total" -v th="$threshold" 'BEGIN { exit (t + 0 < th + 0) ? 1 : 0 }'; then
  printf 'Coverage %s%% is below the required %s%%\n' "$total" "$threshold" >&2
  exit 1
fi

printf 'Total line coverage: %.1f%%\n' "$total"
