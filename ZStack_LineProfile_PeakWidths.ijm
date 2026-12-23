// Z-Stack Line-Profile Peak Widths
// Version 1.3.0
//
// Measures the widths of intensity peaks (for example, stereocilia labelled with
// phalloidin) along straight lines drawn on single planes of an image stack.
// By default 12 lines are drawn: rows 1-3 of each of 4 cells (C1R1 ... C4R3).
//
// Peak detection and both width calculations are unchanged from version 1.1,
// the version used for the published measurements (see legacy/ and CHANGELOG.md).
//
// Width reported in the paper: column Baseline_Width.
// Usage, outputs, limitations and license: see README.md.
//
// Requires ImageJ 1.53g or later (Fiji is recommended).
//
// Interactive use:  open the stack, then run the macro.
// Unattended use:   runMacro(path, "lines=<lines.zip>;out=<folder>/")
//                   re-measures saved lines on the active image, with no dialogs.

macro "Z-Stack Line-Profile Peak Widths" {
  requires("1.53g");
  if (nImages == 0) exit("Open an image stack first.");

  imageID = getImageID();
  title = getTitle();
  arg = getArgument();
  unattended = lengthOf(arg) > 0;

  // ---- Settings ----------------------------------------------------------
  nCells = 4;
  nRows = 3;
  rollingRadius = 0;       // 0 = background was already subtracted
  maxPeaks = 3;            // lines with more peaks than this are flagged
  savePeakPlots = true;
  saveProfiles = true;
  linesFile = "";

  if (unattended) {
    linesFile = getOption(arg, "lines");
    dir = getOption(arg, "out");
    plots = getOption(arg, "plots");
    if (plots == "no") savePeakPlots = false;
    if (linesFile == "" || dir == "") exit("Unattended use needs lines=<file>;out=<folder>/");
  } else {
    dir = getDirectory("Choose an output folder");
    Dialog.create("Line-profile peak widths");
    Dialog.addNumber("Number of cells", nCells);
    Dialog.addNumber("Rows per cell", nRows);
    Dialog.addNumber("Expected peaks per line (more are flagged)", maxPeaks);
    Dialog.addNumber("Subtract background: rolling-ball radius (pixels; 0 = already done)", rollingRadius);
    Dialog.addCheckbox("Save peak plots (use these to check every line)", savePeakPlots);
    Dialog.addCheckbox("Save intensity profiles", saveProfiles);
    Dialog.addCheckbox("Re-measure lines saved earlier (_lines.zip)", false);
    Dialog.show();
    nCells = Dialog.getNumber();
    nRows = Dialog.getNumber();
    maxPeaks = Dialog.getNumber();
    rollingRadius = Dialog.getNumber();
    savePeakPlots = Dialog.getCheckbox();
    saveProfiles = Dialog.getCheckbox();
    if (Dialog.getCheckbox()) linesFile = File.openDialog("Choose the saved lines (_lines.zip)");
  }

  // ---- Calibration -------------------------------------------------------
  selectImage(imageID);
  getPixelSize(unit, pixelWidth, pixelHeight);
  if (unit == "pixel" || unit == "pixels" || unit == "") {
    unit = "pixels";
    pixelWidth = 1;
    pixelHeight = 1;
    if (!unattended) showMessageWithCancel("No scale", "This image has no scale. Widths will be in pixels. Continue?");
  }
  if (abs(pixelWidth - pixelHeight) > 0.001 * pixelWidth) exit("Pixels must be square.");

  if (rollingRadius > 0) run("Subtract Background...", "rolling=" + rollingRadius + " stack");

  // ---- Lines -------------------------------------------------------------
  remeasure = lengthOf(linesFile) > 0;
  roiManager("reset");
  if (remeasure) {
    roiManager("open", linesFile);
    numLines = roiManager("count");
  } else {
    numLines = nCells * nRows;
  }

  results = "Line_Label,Peak_Number,Position,Height,FWHM,Baseline_Width," +
            "Slice,Peaks_On_Line,FWHM_Spans_Neighbor,Flag\n";
  profiles = "Line_Label,Distance_" + unit + ",Gray_Value\n";
  numFlagged = 0;

  for (lineIndex = 0; lineIndex < numLines; lineIndex++) {
    selectImage(imageID);

    if (remeasure) {
      roiManager("select", lineIndex);
      lineLabel = Roi.getName;
    } else {
      lineLabel = "C" + (floor(lineIndex / nRows) + 1) + "R" + (lineIndex % nRows + 1);
      setTool("line");
      ok = false;
      while (!ok) {
        run("Select None");   // so that an earlier line cannot be measured twice
        waitForUser("Line " + (lineIndex + 1) + " of " + numLines + ": " + lineLabel,
                    "Go to the plane for this row, draw a line through " + maxPeaks + " neighbors\n" +
                    "in the row (2 if necessary), then click OK.");
        selectImage(imageID);
        ok = selectionType() == 5;
        if (!ok) showMessage("No straight line", "Draw a straight line for " + lineLabel + ".");
      }
      Roi.setName(lineLabel);
      if (Stack.isHyperstack) {
        Stack.getPosition(ch, sl, fr);
        Roi.setPosition(ch, sl, fr);
      } else if (nSlices > 1) {
        Roi.setPosition(getSliceNumber());
      }
      roiManager("add");
    }

    slice = getSliceNumber();
    getLine(x1, y1, x2, y2, lineWidth);
    y = getProfile();
    lineLength = Math.sqrt((x2-x1)*(x2-x1) + (y2-y1)*(y2-y1));
    x = newArray(y.length);
    for (j = 0; j < y.length; j++) {
      x[j] = j * lineLength * pixelWidth / (y.length - 1);
      profiles = profiles + lineLabel + "," + x[j] + "," + y[j] + "\n";
    }

    // Peaks are found on a smoothed copy; heights and widths use the raw profile
    peaks = findPeaksImproved(smoothData(y, 3), x);
    flag = "";
    if (peaks.length > maxPeaks) flag = "more_than_" + maxPeaks + "_peaks";
    if (peaks.length == 0) flag = "no_peaks";
    if (flag != "") {
      numFlagged++;
      print("CHECK " + title + " " + lineLabel + ": " + flag);
    }
    if (peaks.length == 0) results = results + lineLabel + ",0,NaN,NaN,NaN,NaN," + slice + ",0,NaN," + flag + "\n";

    if (savePeakPlots) {
      Plot.create("Peaks " + lineLabel, "Distance (" + unit + ")", "Intensity");
      Plot.setColor("black");
      Plot.add("line", x, y);
    }

    for (p = 0; p < peaks.length; p++) {
      pos = peaks[p];
      fwhm = measurePeakWidth(x, y, pos);

      // Baseline_Width is measured within 30 samples of the peak
      lo = Math.max(0, pos - 30);
      hi = Math.min(y.length - 1, pos + 30);
      baselineWidth = measurePeakBaselineWidth(Array.slice(x, lo, hi + 1), Array.slice(y, lo, hi + 1), pos - lo);

      spans = spansNeighbor(y, peaks, p);
      results = results + lineLabel + "," + (p + 1) + "," + x[pos] + "," + y[pos] + "," + fwhm + "," +
                baselineWidth + "," + slice + "," + peaks.length + "," + spans + "," + flag + "\n";

      if (savePeakPlots) {
        Plot.setColor("red");
        Plot.drawLine(x[pos], 0, x[pos], y[pos]);
        Plot.setColor("blue");
        Plot.drawLine(x[pos] - baselineWidth/2, y[pos]/2, x[pos] + baselineWidth/2, y[pos]/2);
      }
    }

    if (savePeakPlots) {
      Plot.setColor("black");
      Plot.addText("Red: peak. Blue: length of Baseline_Width, centered on the peak. " + flag, 0, 0);
      Plot.show();
      plotID = getImageID();
      wait(100);
      saveAs("PNG", dir + title + "_" + lineLabel + "_peaks_plot.png");
      selectImage(plotID);
      close();
    }
  }

  // ---- Save --------------------------------------------------------------
  File.saveString(results, dir + title + "_all_peaks.csv");
  if (saveProfiles) File.saveString(profiles, dir + title + "_profiles.csv");
  if (!remeasure) roiManager("save", dir + title + "_lines.zip");

  settings = "macro_version,1.3.0\nimagej_version," + getVersion() + "\nimage," + title +
             "\npixel_size," + d2s(pixelWidth, 6) + "\nunit," + unit + "\nline_width_pixels," + Math.max(1, lineWidth) +
             "\nrolling_ball_radius_in_macro," + rollingRadius + "\nexpected_peaks_per_line," + maxPeaks +
             "\nlines_measured," + numLines + "\nlines_flagged," + numFlagged + "\n";
  File.saveString(settings, dir + title + "_settings.csv");

  if (!unattended) showMessage("Done", numLines + " lines measured; " + numFlagged + " flagged.\n" +
                               "Check the peak plots before using the widths.");
}

// Read one key from "key=value;key=value"
function getOption(arg, key) {
  items = split(arg, ";");
  for (i = 0; i < items.length; i++)
    if (startsWith(items[i], key + "=")) return substring(items[i], lengthOf(key) + 1);
  return "";
}

// 1 if the signal stays above half of this peak's height all the way to the next
// peak on either side, so that FWHM covers more than one peak; otherwise 0
function spansNeighbor(y, peaks, p) {
  half = y[peaks[p]] / 2;
  if (p > 0) {
    if (lowest(y, peaks[p-1], peaks[p]) > half) return 1;
  }
  if (p < peaks.length - 1) {
    if (lowest(y, peaks[p], peaks[p+1]) > half) return 1;
  }
  return 0;
}

function lowest(y, from, to) {
  m = y[from];
  for (i = from; i <= to; i++) if (y[i] < m) m = y[i];
  return m;
}

// ============================================================================
// Measurement functions. Unchanged from version 1.1: editing them changes the
// published widths.
// ============================================================================

// Improved function to find peaks with better sensitivity and adjustable parameters
function findPeaksImproved(profile, xValues) {
  // Calculate noise level for adaptive thresholding
  noiseLevel = calculateNoiseLevel(profile);
  
  // Find range of values to set proper threshold
  minValue = profile[0];
  maxValue = profile[0];
  for (i=1; i<profile.length; i++) {
    if (profile[i] < minValue) minValue = profile[i];
    if (profile[i] > maxValue) maxValue = profile[i];
  }
  
  // Calculate adaptive threshold (start with 10% above the minimum)
  baseThreshold = minValue + (maxValue - minValue) * 0.1;
  threshold = Math.max(baseThreshold, minValue + noiseLevel * 3);
  
  print("Peak detection threshold: " + threshold);
  
  // Use smaller minimum distance between peaks for better sensitivity
  minDist = 5;
  
  // Temporary array to store potential peaks
  potentialPeaks = newArray(0);
  
  // First pass: find all local maxima
  for (i=2; i<profile.length-2; i++) {
    // Check if this point is higher than neighboring points
    if (profile[i] > profile[i-1] && profile[i] > profile[i+1] && profile[i] > threshold) {
      // Ensure it's a real peak by checking further neighbors
      if (profile[i] >= profile[i-2] && profile[i] >= profile[i+2]) {
        potentialPeaks = Array.concat(potentialPeaks, i);
      }
    }
  }
  
  print("Found " + potentialPeaks.length + " potential peaks before refinement");
  
  // Second pass: refine peaks and apply minimum distance
  peaks = newArray(0);
  if (potentialPeaks.length > 0) {
    // Add the first peak
    peaks = Array.concat(peaks, potentialPeaks[0]);
    
    // Process the rest, applying minimum distance
    for (i=1; i<potentialPeaks.length; i++) {
      peakIdx = potentialPeaks[i];
      
      // Check if we're far enough from the last detected peak
      addPeak = true;
      for (j=0; j<peaks.length; j++) {
        dist = abs(peakIdx - peaks[j]);
        
        // Calculate actual distance in x units
        actualDist = abs(xValues[peakIdx] - xValues[peaks[j]]);
        xRange = abs(xValues[xValues.length-1] - xValues[0]);
        
        // Use minimum distance as fraction of total range
        minActualDist = xRange * 0.03;  // 3% of total range as minimum distance
        
        if (dist < minDist || actualDist < minActualDist) {
          // If there are two peaks close together, keep the higher one
          if (profile[peakIdx] > profile[peaks[j]]) {
            // Replace the old peak with the new one
            peaks[j] = peakIdx;
          }
          addPeak = false;
          break;
        }
      }
      
      if (addPeak) {
        peaks = Array.concat(peaks, peakIdx);
      }
    }
    
    // Sort peaks by position (left to right)
    peaks = sortArray(peaks);
  }
  
  return peaks;
}

// Calculate noise level in the profile
function calculateNoiseLevel(data) {
  // Calculate first derivatives
  derivatives = newArray(data.length-1);
  for (i=0; i<data.length-1; i++) {
    derivatives[i] = abs(data[i+1] - data[i]);
  }
  
  // Sort and take median as noise level estimate
  sorted = Array.copy(derivatives);
  Array.sort(sorted);
  
  // Median of derivatives as noise level
  if (sorted.length % 2 == 0) {
    noiseLevel = (sorted[sorted.length/2] + sorted[sorted.length/2 - 1]) / 2;
  } else {
    noiseLevel = sorted[Math.floor(sorted.length/2)];
  }
  
  return noiseLevel;
}

// Function to sort an array (basic bubble sort)
function sortArray(arr) {
  sorted = Array.copy(arr);
  n = sorted.length;
  for (i=0; i<n-1; i++) {
    for (j=0; j<n-i-1; j++) {
      if (sorted[j] > sorted[j+1]) {
        // Swap
        temp = sorted[j];
        sorted[j] = sorted[j+1];
        sorted[j+1] = temp;
      }
    }
  }
  return sorted;
}

// Function to smooth data using moving average
function smoothData(data, windowSize) {
  smoothed = newArray(data.length);
  halfWindow = Math.floor(windowSize/2);
  
  for (i = 0; i < data.length; i++) {
    sum = 0;
    count = 0;
    for (j = i-halfWindow; j <= i+halfWindow; j++) {
      if (j >= 0 && j < data.length) {
        sum += data[j];
        count++;
      }
    }
    smoothed[i] = sum / count;
  }
  return smoothed;
}

// Function to measure peak width at half maximum using distance values
function measurePeakWidth(x, y, peakPos) {
  peakHeight = y[peakPos];
  halfHeight = peakHeight / 2;
  
  // Find left half-maximum position
  leftPos = peakPos;
  while (leftPos > 0 && y[leftPos] > halfHeight) {
    leftPos--;
  }
  
  // Interpolate for more accurate position
  leftX = interpolateThresholdCrossing(x, y, leftPos, leftPos+1, halfHeight);
  
  // Find right half-maximum position
  rightPos = peakPos;
  while (rightPos < y.length - 1 && y[rightPos] > halfHeight) {
    rightPos++;
  }
  
  // Interpolate for more accurate position
  rightX = interpolateThresholdCrossing(x, y, rightPos-1, rightPos, halfHeight);
  
  // Calculate full width at half maximum in actual distance units
  width = abs(rightX - leftX);
  return width;
}

// Improved function to measure peak baseline width
function measurePeakBaselineWidth(xVals, yVals, peakIdx) {
  if (yVals.length < 5) {
    print("Error: Not enough data points for baseline width calculation");
    return 0;
  }
  
  // Get the peak position and value
  peakValue = yVals[peakIdx];
  
  // Find local minima on left and right sides to define the peak boundaries
  leftMin = findLeftLocalMinimum(yVals, peakIdx);
  rightMin = findRightLocalMinimum(yVals, peakIdx);
  
  if (leftMin == -1 || rightMin == -1) {
    print("Warning: Could not find good peak boundaries");
    // Fallback method if we can't find good local minima
    return estimateBaselineWidthByThreshold(xVals, yVals, peakIdx);
  }
  
  // Get the baseline values at the left and right boundaries
  leftBaseline = yVals[leftMin];
  rightBaseline = yVals[rightMin];
  
  // Calculate a linear baseline between the two points
  baselineSlope = (rightBaseline - leftBaseline) / (xVals[rightMin] - xVals[leftMin]);
  
  // Calculate the peak height above this sloped baseline
  maxHeightAboveBaseline = 0;
  for (i = leftMin; i <= rightMin; i++) {
    // Calculate baseline value at this x position
    baselineVal = leftBaseline + baselineSlope * (xVals[i] - xVals[leftMin]);
    heightAboveBaseline = yVals[i] - baselineVal;
    if (heightAboveBaseline > maxHeightAboveBaseline) {
      maxHeightAboveBaseline = heightAboveBaseline;
    }
  }
  
  // Define a threshold for the width calculation
  // Use a percentage of the peak height above baseline
  threshold = 0.05 * maxHeightAboveBaseline;
  
  // Find the intersections of the peak with threshold above sloped baseline
  leftIdx = peakIdx;
  rightIdx = peakIdx;
  
  // Find left intersection
  while (leftIdx > leftMin) {
    baselineVal = leftBaseline + baselineSlope * (xVals[leftIdx] - xVals[leftMin]);
    if (yVals[leftIdx] - baselineVal < threshold) {
      break;
    }
    leftIdx--;
  }
  
  // Find right intersection
  while (rightIdx < rightMin) {
    baselineVal = leftBaseline + baselineSlope * (xVals[rightIdx] - xVals[leftMin]);
    if (yVals[rightIdx] - baselineVal < threshold) {
      break;
    }
    rightIdx++;
  }
  
  // Interpolate for more accurate positions
  leftX = interpolateThresholdCrossing(xVals, yVals, leftIdx, leftIdx+1, 
         leftBaseline + baselineSlope * (xVals[leftIdx] - xVals[leftMin]) + threshold);
  
  rightX = interpolateThresholdCrossing(xVals, yVals, rightIdx-1, rightIdx, 
          leftBaseline + baselineSlope * (xVals[rightIdx] - xVals[leftMin]) + threshold);
  
  // Calculate width
  width = abs(rightX - leftX);
  return width;
}

// Find the left local minimum from a peak position
function findLeftLocalMinimum(data, peakPos) {
  if (peakPos <= 1) return 0;
  
  // Look for a local minimum to the left of the peak
  for (i = peakPos-1; i > 1; i--) {
    // Check if this is a local minimum
    if (data[i] <= data[i-1] && data[i] <= data[i+1]) {
      return i;
    }
    
    // If we see a rising trend (next value is higher), 
    // we've gone past the minimum valley
    if (data[i-1] > data[i]) {
      return i;
    }
    
    // If we've gone down more than 50% from the peak,
    // consider this the boundary
    if (data[i] < data[peakPos] * 0.5) {
      return i;
    }
  }
  
  // If no good minimum found, return the leftmost point
  return 0;
}

// Find the right local minimum from a peak position
function findRightLocalMinimum(data, peakPos) {
  if (peakPos >= data.length-2) return data.length-1;
  
  // Look for a local minimum to the right of the peak
  for (i = peakPos+1; i < data.length-1; i++) {
    // Check if this is a local minimum
    if (data[i] <= data[i-1] && data[i] <= data[i+1]) {
      return i;
    }
    
    // If we see a rising trend, we've gone past the minimum valley
    if (data[i+1] > data[i]) {
      return i;
    }
    
    // If we've gone down more than 50% from the peak,
    // consider this the boundary
    if (data[i] < data[peakPos] * 0.5) {
      return i;
    }
  }
  
  // If no good minimum found, return the rightmost point
  return data.length-1;
}

// Estimate baseline width using a threshold approach
function estimateBaselineWidthByThreshold(xVals, yVals, peakPos) {
  // Find min and max in the data
  minVal = yVals[0];
  maxVal = yVals[0];
  for (i = 1; i < yVals.length; i++) {
    if (yVals[i] < minVal) minVal = yVals[i];
    if (yVals[i] > maxVal) maxVal = yVals[i];
  }
  
  // Use 5% above minimum as the threshold
  threshold = minVal + 0.05 * (maxVal - minVal);
  
  // Find left intersection
  leftIdx = peakPos;
  while (leftIdx > 0 && yVals[leftIdx] > threshold) {
    leftIdx--;
  }
  
  // Find right intersection
  rightIdx = peakPos;
  while (rightIdx < yVals.length-1 && yVals[rightIdx] > threshold) {
    rightIdx++;
  }
  
  // Interpolate for more accurate positions
  leftX = interpolateThresholdCrossing(xVals, yVals, leftIdx, leftIdx+1, threshold);
  rightX = interpolateThresholdCrossing(xVals, yVals, rightIdx-1, rightIdx, threshold);
  
  // Calculate width
  width = abs(rightX - leftX);
  return width;
}

// Interpolate to find where the data crosses a threshold
function interpolateThresholdCrossing(xVals, yVals, idx1, idx2, threshold) {
  if (idx1 < 0) return xVals[0];
  if (idx2 >= xVals.length) return xVals[xVals.length-1];
  
  y1 = yVals[idx1];
  y2 = yVals[idx2];
  x1 = xVals[idx1];
  x2 = xVals[idx2];
  
  // Ensure the indices are ordered correctly
  if (idx1 > idx2) {
    temp = idx1;
    idx1 = idx2;
    idx2 = temp;
    
    temp = y1;
    y1 = y2;
    y2 = temp;
    
    temp = x1;
    x1 = x2;
    x2 = temp;
  }
  
  // If values are the same, return the midpoint
  if (y1 == y2) return (x1 + x2) / 2;
  
  // Handle threshold outside the range
  if ((threshold < y1 && threshold < y2) || (threshold > y1 && threshold > y2)) {
    return (x1 + x2) / 2;  // Return midpoint if threshold is outside range
  }
  
  // Linear interpolation
  fraction = (threshold - y1) / (y2 - y1);
  
  // Safety check - ensure fraction is within range
  if (fraction < 0) fraction = 0;
  if (fraction > 1) fraction = 1;
  
  return x1 + fraction * (x2 - x1);
}
