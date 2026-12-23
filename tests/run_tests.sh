#!/bin/bash
# Check that this version gives the same peaks and widths as version 1.1, and the
# expected values for the example. Needs Java, Python 3 and a display (or xvfb-run).
# Usage: IJ_JAR=/path/to/ij.jar tests/run_tests.sh [stack.tif lines.csv]
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
stack=${1:-$root/example/example_stack.tif}
lines=${2:-$root/example/example_lines.csv}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/new" "$tmp/old"
python3 "$root/tests/patch_legacy.py" "$root/legacy/ZStack_MultiProfile_PeakAnalysis_v1.1.ijm" "$tmp/lines.zip" "$tmp/old/" > "$tmp/legacy.ijm"
cat > "$tmp/run.ijm" <<M
open("$stack"); id = getImageID();
runMacro("$root/tests/make_lines.ijm", "csv=$lines;out=$tmp/lines.zip");
selectImage(id);
runMacro("$root/ZStack_LineProfile_PeakWidths.ijm", "lines=$tmp/lines.zip;out=$tmp/new/;plots=${PLOTS:-no}");
selectImage(id);
runMacro("$tmp/legacy.ijm");
M
run=(java -cp "$IJ_JAR" ij.ImageJ -batch "$tmp/run.ijm")
if [ -z "${DISPLAY:-}" ]; then run=(xvfb-run -a "${run[@]}"); fi
timeout 300 "${run[@]}" || { echo "ImageJ stopped or timed out (a macro error opens a dialog)"; exit 1; }
if [ -n "${KEEP:-}" ]; then mkdir -p "$KEEP"; cp -r "$tmp/new" "$tmp/old" "$tmp/lines.zip" "$KEEP"; fi
if [ $# -eq 0 ]; then expected=$root/example/expected_all_peaks.csv; else expected=""; fi
python3 "$root/tests/compare.py" "$tmp"/new/*_all_peaks.csv "$tmp"/old/*_all_peaks.csv $expected
