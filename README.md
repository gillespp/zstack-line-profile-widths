# Z-stack line-profile peak widths

An ImageJ/Fiji macro that measures the widths of neighboring intensity peaks along lines drawn on an image stack. It was written to measure the diameters of inner hair cell stereocilia, labeled with phalloidin, in lattice SIM stacks.

Authors: Jocelyn F. Krey and Peter G. Barr-Gillespie. License: MIT (see `LICENSE`). Version 1.3.0.

Archived version: https://doi.org/10.5281/zenodo.25584191. Development version: https://github.com/gillespp/zstack-line-profile-widths

By default the user draws 12 lines per stack: rows 1–3 of each of four cells, labeled `C1R1` to `C4R3`.

## Requirements

- Fiji or ImageJ, version 1.53g or later. The published measurements used Fiji 2.16.0/1.54p. This version was tested in ImageJ 1.54g on Linux.
- A calibrated stack with square pixels.

## Use

1. Open the stack.
2. Subtract the background from the whole stack: **Process > Subtract Background**, rolling-ball radius 50 pixels (the published setting). Alternatively, enter the radius in the macro's dialog. Do not do both.
3. Set the line width to 1 pixel (double-click the line tool).
4. Run `ZStack_LineProfile_PeakWidths.ijm` (**Plugins > Macros > Run**) and choose an output folder.
5. For each prompt, go to the plane where that row is clearest and draw a straight line along the row through three neighboring, well-separated stereocilia (two if necessary), in the upper third of the stereocilia, just below the tips. Each row can be measured in a different plane. Start and end the line in the dark space beyond the outer stereocilia. If there is no dark space, stop just before the middle of the next stereocilium.
6. Check every peak plot. Each peak should be one stereocilium.

To repeat a measurement, tick **Re-measure lines saved earlier** and choose the `_lines.zip` file.

## Output

Files are named after the image.

| File | Content |
|---|---|
| `_all_peaks.csv` | One row per peak (columns below) |
| `_lines.zip` | The lines and their planes, as an ImageJ ROI set |
| `_profiles.csv` | Intensity profiles (optional) |
| `_<line>_peaks_plot.png` | Profile with the detected peaks (optional) |
| `_settings.csv` | Macro version, ImageJ version, pixel size and settings |

| Column | Meaning |
|---|---|
| `Line_Label`, `Peak_Number` | Line, and peak order along the line |
| `Position`, `Height` | Distance along the line, and intensity of the peak |
| `FWHM` | Full width at half of the peak height, with height measured from zero |
| `Baseline_Width` | **The width used in the paper** (see below) |
| `Slice` | Plane measured |
| `Peaks_On_Line` | Number of peaks found on the line |
| `FWHM_Spans_Neighbor` | 1 if the signal to a neighboring peak never falls to half height, so `FWHM` covers more than one peak |
| `Flag` | `more_than_3_peaks` (or the number set in the dialog) or `no_peaks` |

In the published data set, lines with four or more peaks were excluded.

## How the widths are measured

**Peaks** are local maxima of the profile after three-point smoothing. They must exceed the profile minimum by 10% of the intensity range, and by three times the noise (the median difference between adjacent points). Peaks closer than 5 samples or 3% of the line length are merged, keeping the higher one. All heights and widths use the unsmoothed profile.

**`Baseline_Width`** is measured within 30 samples of the peak. On each side, the peak's edge is the first point where the profile stops falling or drops below half of the peak height. A straight line joins the two edges, and the width is taken where the profile rises 5% above that line.

For well-separated peaks this is close to a full width at half maximum: about 0.02 µm larger in our data. For peaks that touch, it stops at the trough between them, where `FWHM` runs on into the neighbor. Despite its name, it is not the width at the base of the peak.

## Limitations

- Widths include the blur of the microscope. In simulations with a 0.209 µm (FWHM) blur, isolated disks of 0.15 and 0.20 µm measured 0.25 and 0.27 µm; disks of 0.30 µm or more measured within 0.02 µm of their true diameter.
- When neighbors are about as far apart as the blur, `Baseline_Width` depends on their spacing and not on their diameter.
- Leftover background makes peaks look wider: by about 0.02–0.03 µm when it is 10% of the peak signal. Uniform changes in brightness have no effect.
- A single noisy point can end the search for a peak's edge early and make `Baseline_Width` too small. Check peaks where it is well below `FWHM`.
- `Baseline_Width` changes in steps of up to one pixel, so average several stereocilia.

## Example and tests

`example/` holds a synthetic stack of blurred disks of known diameter, the lines, and the expected output. `make_example.py` regenerates the stack.

```bash
IJ_JAR=/path/to/ij.jar tests/run_tests.sh
```

The test measures the example with this version and with version 1.1 (`legacy/`), the version used for the published data. It passes only if every peak position, height and width is identical. It needs Java, Python 3 and a display or `xvfb-run`. The same comparison also passed on 60 lines (192 peaks) drawn on a crop of a real image, which is not included.

## Citation

If you use this macro, please cite the paper and the archived release.

Krey JF, Chatterjee P, Lopez C, Barr-Gillespie PG. Development of cochlear inner hair cell stereocilia. I. Quantitation of hair-bundle dimensions. [Journal, year, and DOI to be added on publication.]

Krey JF, Barr-Gillespie PG. Z-stack line-profile peak widths, version 1.3.0. Zenodo. Zenodo. https://doi.org/10.5281/zenodo.25584191.

See `CITATION.cff`.

## License

MIT. See `LICENSE`.
