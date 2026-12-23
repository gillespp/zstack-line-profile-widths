"""Compare _all_peaks.csv files: new version vs version 1.1 (exact text), and vs the expected example output."""
import csv
import sys

COLS = ["Line_Label", "Peak_Number", "Position", "Height", "FWHM", "Baseline_Width"]


def read(path):
    with open(path, newline="") as f:
        return [tuple(r[c] for c in COLS) for r in csv.DictReader(f) if r["Peak_Number"] != "0"]


new = read(sys.argv[1])
ok = True
for name, path in zip(("version 1.1", "expected example output"), sys.argv[2:]):
    ref = read(path)
    same = new == ref
    ok &= same
    print(f"{'PASS' if same else 'FAIL'}: {len(new)} peaks, compared with {name} ({len(ref)} peaks)")
    if not same:
        for a, b in list(zip(new, ref)):
            if a != b:
                print("  first difference:", a, b)
                break
sys.exit(0 if ok and new else 1)
