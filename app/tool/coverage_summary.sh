#!/usr/bin/env bash
# Prints the line coverage of coverage/lcov.info (made by `flutter test --coverage`) and fails when it is below a
# minimum. Generated files (*.g.dart) are left out: nobody writes them, so a test of them says nothing.
# Usage, from app/: tool/coverage_summary.sh [minimum percent, default 0] [lcov file]
set -euo pipefail

min="${1:-0}"
file="${2:-coverage/lcov.info}"

if [ ! -f "$file" ]; then
  echo "No coverage file at $file. Run: flutter test --coverage" >&2
  exit 2
fi

awk -v min="$min" '
  /^SF:/ { skip = ($0 ~ /\.g\.dart$/); if (!skip) files++ }
  /^LF:/ { if (!skip) found += substr($0, 4) }
  /^LH:/ { if (!skip) hit += substr($0, 4) }
  END {
    if (found == 0) { print "The coverage file has no lines."; exit 2 }
    pct = 100 * hit / found
    printf "Line coverage: %.1f%% (%d of %d lines, %d files)\n", pct, hit, found, files
    printf "Minimum: %s%%\n", min
    if (pct < min) { print "Below the minimum."; exit 1 }
  }
' "$file"
