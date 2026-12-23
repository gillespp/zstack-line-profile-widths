# Changelog

## 1.3.0 (December 2026)

First public release. Peak detection and both width calculations are unchanged from 1.1.

- Saves the lines and their planes, and can re-measure them later.
- Records the plane, the number of peaks per line, and whether `FWHM` covers a neighbor.
- Flags lines with more peaks than expected.
- Clears the previous line before each prompt, so that a line cannot be measured twice by mistake.
- Checks the image calibration. Can subtract the background from the stack.
- Number of cells and rows can be changed.
- Writes profiles as one comma-separated file, and the settings as a second file.
- Removes the combined plot of all lines, which had ten colors for twelve lines.
- Peak plots show `Baseline_Width`, the published width, in place of `FWHM`.

## 1.2 (not released)

Trial version with trough-based widths. Not used for any published data.

## 1.1 (2025)

Version used for the published measurements. Kept unchanged in `legacy/`.
