#!/bin/sh
# The checks CI runs: formatting, analysis, and every package's tests and benchmarks. More checks arrive with the slices that need
# them: the dependency direction of core with the first optional package, the widget checks with the kits, the
# scenario table and the web builds with the examples.
set -e
cd "$(dirname "$0")/.."
# The frozen output that the reference test compares with is left as it is.
find . -name '*.dart' -not -path '*/.dart_tool/*' -not -path './.rialto-spec/*' -not -path '*/test/reference/expected/*' -print0 |
  xargs -0 dart format --output=none --set-exit-if-changed
dart analyze --fatal-infos
# The vectors of the dates and times are those of rialto-spec (K2.13, K2.14): fabrio_core tests a copy, which may not
# drift from it. CI checks rialto-spec out into .rialto-spec; locally, RIALTO_SPEC names it, or it is next to fabrio.
vectors=examples/types/date-time-values.json
spec="${RIALTO_SPEC:-../../rialto/rialto-spec}"
[ -d .rialto-spec ] && spec=.rialto-spec
if [ -f "$spec/$vectors" ]; then
  echo "== vectors of $spec"
  # A checkout on Windows may give the copy of rialto-spec CRLF line endings: only the content counts.
  if ! diff -q --strip-trailing-cr "$spec/$vectors" packages/fabrio_core/test/temporal/vectors/date-time-values.json >/dev/null; then
    echo "packages/fabrio_core/test/temporal/vectors/date-time-values.json differs from $vectors of rialto-spec: copy it over." >&2
    exit 1
  fi
elif [ -n "${CI:-}" ]; then
  echo "$vectors of rialto-spec not found in $spec." >&2
  exit 1
else
  echo "== vectors: skipped, no rialto-spec in $spec (set RIALTO_SPEC)"
fi
# The test runs the vectors in the browser too, from Dart that tool/generate_vectors.dart writes from the copy.
dart run tool/generate_vectors.dart --check
for package in packages/*/; do
  [ -d "$package/test" ] || continue
  echo "== $package"
  (cd "$package" && dart test)
done
# The speed of the runtime, compiled as an app runs it: a benchmark fails when a case is slower than its budget.
mkdir -p .dart_tool/benchmark
for benchmark in packages/*/benchmark/*_benchmark.dart; do
  [ -f "$benchmark" ] || continue
  echo "== $benchmark"
  compiled=".dart_tool/benchmark/$(basename "$benchmark" .dart)"
  dart compile exe "$benchmark" -o "$compiled" >/dev/null
  "$compiled"
done
