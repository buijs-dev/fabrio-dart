#!/bin/sh
# The checks CI runs: formatting, analysis, and every package's tests and benchmarks. More checks arrive with the slices that need
# them: the dependency direction of core with the first optional package, the widget checks with the kits, the
# scenario table and the web builds with the examples.
set -e
cd "$(dirname "$0")/.."
# The frozen output that the reference test compares with is left as it is.
find . -name '*.dart' -not -path '*/.dart_tool/*' -not -path '*/test/reference/expected/*' -print0 |
  xargs -0 dart format --output=none --set-exit-if-changed
dart analyze --fatal-infos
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
